import UIKit
import SwiftUI
import GoogleMobileAds
import UserMessagingPlatform
import AppTrackingTransparency

class GameViewController: UIViewController {

    override func viewDidLoad() {
        super.viewDidLoad()

        // Show the game immediately; ads initialize after consent is resolved.
        let vc = UIHostingController(rootView: ContentView())
        addChild(vc)
        vc.view.frame = view.bounds
        vc.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        view.addSubview(vc.view)
        vc.didMove(toParent: self)

        // The prompts below also stay off the title screen: nothing should cover
        // the prologue. This hears about CONTINUE and NEW HERO.
        NotificationCenter.default.addObserver(
            forName: .titleDone, object: nil, queue: .main
        ) { [weak self] _ in
            // A moment for the next screen to fade in, so the prompt comes
            // after the button has visibly done its job.
            DispatchQueue.main.asyncAfter(deadline: .now() + 1) { self?.titleIsGone() }
        }

        // Ad consent + the tracking (ATT) prompt wait until the first-session
        // tutorial is done: two system dialogs before the player has tapped
        // anything is a fast way to lose them. No ads are shown during the
        // tutorial anyway. Returning players (tutorial done, or saw the old
        // intro) go straight through.
        let returning = TutorialStep.current == .done
            || UserDefaults.standard.bool(forKey: "com.oneMoreFloor.seenIntro")
        if returning {
            requestConsentThenStartAds()
        } else {
            tutorialObserver = NotificationCenter.default.addObserver(
                forName: .tutorialFinished, object: nil, queue: .main
            ) { [weak self] _ in
                guard let self else { return }
                if let observer = self.tutorialObserver {
                    NotificationCenter.default.removeObserver(observer)
                    self.tutorialObserver = nil
                }
                self.requestConsentThenStartAds()
            }
        }
    }

    /// Waits for the tutorial to finish (first launch only).
    private var tutorialObserver: NSObjectProtocol?

    // MARK: - Keeping prompts off the title screen

    /// True once the player has pressed the title's button in this launch.
    private var hasLeftTitle = false
    /// Whatever is waiting for that.
    private var afterTitle: [() -> Void] = []

    private func titleIsGone() {
        hasLeftTitle = true
        let waiting = afterTitle
        afterTitle = []
        waiting.forEach { $0() }
    }

    /// Runs `next` once the title is gone, or right away if it already is.
    private func offTheTitle(_ next: @escaping () -> Void) {
        if hasLeftTitle { next() } else { afterTitle.append(next) }
    }

    /// Tracking hasn't been answered, or the ad consent form (Europe) is still due.
    nonisolated static func mayAsk(tracking: ATTrackingManager.AuthorizationStatus,
                                   consent: ConsentStatus) -> Bool {
        tracking == .notDetermined || consent == .required
    }

    // MARK: - The prompt chain

    /// Asking Google whether a consent form is due shows nothing and requests no ads,
    /// so that part still happens at launch.
    ///
    /// With nothing left to ask, the chain runs straight through, so ads are ready early
    /// for players who answered long ago. If a prompt may come up it waits for the title
    /// to be gone, and ads wait with it, because they start at the end.
    private func requestConsentThenStartAds() {
        ConsentInformation.shared.requestConsentInfoUpdate(with: Self.consentRequest) { [weak self] error in
            let chain: () -> Void = {
                guard let self else { return }
                // Google couldn't be reached (offline, say). There's no form to show, but
                // an answer from an earlier session still counts, so carry on and check.
                guard error == nil else {
                    self.consentIsSettled()
                    return
                }
                // Shows the form if one is due, and otherwise comes straight back.
                AdManager.shared.consentFormMayBeUp = true
                ConsentForm.loadAndPresentIfRequired(from: self) { [weak self] _ in
                    AdManager.shared.consentFormMayBeUp = false
                    self?.consentIsSettled()
                }
            }
            if Self.mayAsk(tracking: ATTrackingManager.trackingAuthorizationStatus,
                           consent: ConsentInformation.shared.consentStatus) {
                self?.offTheTitle(chain)
            } else {
                chain()
            }
        }
    }

    /// What to ask Google at launch. Normally nothing special (nil).
    ///
    /// Debug builds can play the European: `-debugEurope YES` makes Google treat the
    /// simulator as if it were there, and `-debugForgetConsent YES` drops the last answer.
    private static var consentRequest: RequestParameters? {
        #if DEBUG
        if UserDefaults.standard.bool(forKey: "debugForgetConsent") { ConsentInformation.shared.reset() }
        guard UserDefaults.standard.bool(forKey: "debugEurope") else { return nil }
        let debug = DebugSettings()
        debug.geography = .EEA
        let request = RequestParameters()
        request.debugSettings = debug
        return request
        #else
        return nil
        #endif
    }

    /// The consent part is over, one way or another. Google's rule: no ad requests unless
    /// `canRequestAds` says so. That's true outside Europe, after any answer to the form
    /// (a "no" just means less personal ads), and when an earlier session has an answer.
    ///
    /// It's false when there is still no answer, usually because Google couldn't be reached
    /// on a first launch. Then ads and the tracking question both wait, to keep the order
    /// (consent, tracking, ads), and we try again in a while.
    private func consentIsSettled() {
        if ConsentInformation.shared.canRequestAds {
            requestATTIfNeeded { [weak self] in
                self?.startAds()
                self?.signInToGameCenter()
            }
        } else {
            signInToGameCenter()
            failedConsentChecks += 1
            let delay = AdManager.retryDelay(afterFailures: failedConsentChecks)
            DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in
                self?.requestConsentThenStartAds()
            }
        }
    }

    /// Consent checks in a row that ended without permission to request ads.
    private var failedConsentChecks = 0

    /// This is the first moment ads are requested at all: by now the player has
    /// answered consent and tracking, so every request carries those answers.
    /// (AdManager used to start loading at launch, before either was asked.)
    private func startAds() {
        MobileAds.shared.start()
        AdManager.shared.startLoading()
    }

    /// Game Center goes after the consent and tracking dialogs, never alongside them:
    /// its sign-in sheet (signed-out players) or welcome banner would otherwise stack on
    /// top of them. Its banner stays off the title screen too. Anything earned before
    /// sign-in is reported again afterwards (DungeonGame.syncGameCenter).
    private func signInToGameCenter() {
        // A repeated consent check comes through here again; once is enough.
        guard !askedForGameCenter else { return }
        askedForGameCenter = true
        offTheTitle { GameCenterManager.shared.authenticate() }
    }
    private var askedForGameCenter = false

    private func requestATTIfNeeded(then completion: @escaping () -> Void) {
        guard ATTrackingManager.trackingAuthorizationStatus == .notDetermined else {
            completion()
            return
        }
        AdManager.shared.trackingPromptIsUp = true
        ATTrackingManager.requestTrackingAuthorization { _ in
            DispatchQueue.main.async {
                AdManager.shared.trackingPromptIsUp = false
                completion()
            }
        }
    }

    override var prefersStatusBarHidden: Bool { true }

    /// iPhones are portrait only, except the foldable Duo: locked, its big
    /// inner screen would show the game in a narrow strip when held sideways.
    /// (AppDelegate has to allow the same thing for the app as a whole.)
    override var supportedInterfaceOrientations: UIInterfaceOrientationMask {
        if DuoDevice.isCurrent { return .all }
        return UIDevice.current.userInterfaceIdiom == .phone ? .portrait : .all
    }
}
