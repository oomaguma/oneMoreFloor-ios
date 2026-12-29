import GoogleMobileAds
import UserMessagingPlatform
import UIKit

// MARK: - Ad Manager
//
// Every ad in the game is an opt-in rewarded video. There are five spots,
// each with its own AdMob ad unit so their earnings can be compared:
//   • offline — "WATCH AD — 2× GOLD" on the while-you-were-away summary
//   • revive  — SECOND WIND on the game-over card
//   • bonus   — "WATCH AD · DOUBLE THE POT" on the rest-site card
//   • crate   — "WATCH AD · +N MORE" under today's opened supply crate
//   • chest   — OPEN IT on the Sealed Chest floor event
//
// The views only ever ask two things, naming the spot each time:
// `isReady(.crate)` ("WATCH AD" or "LOADING AD…"?) and `show(.crate) { … }`.
// The hard parts (loading, retrying, refreshing stale ads, reloading after
// a show) live in `RewardedSlot` below, written once and used for every spot.
//
// Nothing loads until `startLoading()` is called. GameViewController calls
// it at the very end of the consent → tracking (ATT) chain, so every ad
// request carries the player's consent and tracking answer. Requesting
// earlier, as this file used to at launch, meant a new player's first ads
// went out with neither, which pays less and in the EEA may not fill at all.
//
// Every step is reported to PostHog per placement (see "Ads" in
// AnalyticsManager.swift), so the funnel offered → started → rewarded,
// the failures, and what each view earned can be read straight off a chart.

// MARK: - Placement

/// Which ad spot this is. The raw value is what shows up in analytics.
enum AdPlacement: String {
    case offline   // 2× gold on the while-you-were-away summary
    case revive    // SECOND WIND on the game-over card
    case bonus     // double the pot on the rest-site card
    case crate     // double today's supply crate on the Quests tab
    case chest     // open the Sealed Chest floor event
}

@Observable
@MainActor
final class AdManager {
    static let shared = AdManager()

    // MARK: Ad unit IDs

    // Google's test IDs are used in debug builds so ads always load during development.
    // Release builds use the real AdMob ad unit IDs.
    #if DEBUG
    private static let offlineAdUnitID = "ca-app-pub-3940256099942544/1712485313"
    private static let reviveAdUnitID  = "ca-app-pub-3940256099942544/1712485313"
    private static let bonusAdUnitID   = "ca-app-pub-3940256099942544/1712485313"
    private static let crateAdUnitID   = "ca-app-pub-3940256099942544/1712485313"
    private static let chestAdUnitID   = "ca-app-pub-3940256099942544/1712485313"
    #else
    private static let offlineAdUnitID = "ca-app-pub-2071020921604740/4000392120"
    private static let reviveAdUnitID  = "ca-app-pub-2071020921604740/4054712530"
    // Dedicated "double pot" rewarded unit.
    private static let bonusAdUnitID   = "ca-app-pub-2071020921604740/1634625803"
    // Dedicated "supply crate" rewarded unit.
    private static let crateAdUnitID   = "ca-app-pub-2071020921604740/1712836529"
    // Dedicated "sealed chest" rewarded unit.
    private static let chestAdUnitID   = "ca-app-pub-2071020921604740/4009495678"
    #endif

    // MARK: Slots

    private let offline = RewardedSlot(.offline, adUnitID: AdManager.offlineAdUnitID)
    private let revive  = RewardedSlot(.revive,  adUnitID: AdManager.reviveAdUnitID)
    private let bonus   = RewardedSlot(.bonus,   adUnitID: AdManager.bonusAdUnitID)
    private let crate   = RewardedSlot(.crate,   adUnitID: AdManager.crateAdUnitID)
    private let chest   = RewardedSlot(.chest,   adUnitID: AdManager.chestAdUnitID)

    /// The slot behind each spot. The switch has no `default`, so adding a
    /// new AdPlacement case won't compile until it's given a slot here.
    private func slot(for placement: AdPlacement) -> RewardedSlot {
        switch placement {
        case .offline: return offline
        case .revive:  return revive
        case .bonus:   return bonus
        case .crate:   return crate
        case .chest:   return chest
        }
    }

    /// Whether this spot's ad is loaded, so a view can choose between
    /// "WATCH AD" and "LOADING AD…". Each slot is @Observable itself, so
    /// SwiftUI redraws the button when it flips.
    func isReady(_ placement: AdPlacement) -> Bool {
        slot(for: placement).isReady
    }

    /// True while any ad is on screen. GameView pauses the game loop on it,
    /// so the hero never keeps fighting (or dies) behind a video on AUTO.
    var isShowingAd: Bool {
        [offline, revive, bonus, crate, chest].contains { $0.isShowing }
    }

    // MARK: Privacy questions

    /// Set by GameViewController around its two questions. Plain notes for the game
    /// loop, which looks every tick, so no view has to watch them.
    @ObservationIgnored var trackingPromptIsUp = false
    @ObservationIgnored var consentFormMayBeUp = false

    /// True while the player is answering one of them. They come up over the game, so
    /// the fight has to hold still, or the hero could die behind a question.
    ///
    /// The consent form first has to download, or may not be due at all. The fight only
    /// stops once something is really on screen.
    var isAskingPlayer: Bool {
        trackingPromptIsUp || (consentFormMayBeUp && Self.presentingViewController?.presentingViewController != nil)
    }

    /// Players in Europe (and wherever else Google's message asks for it) must be able to
    /// change their ad choices later. Settings shows its row only for them.
    static var offersPrivacyChoices: Bool {
        ConsentInformation.shared.privacyOptionsRequirementStatus == .required
    }

    /// Opens Google's form with the player's current choices. Returns false if it
    /// couldn't be shown, for instance without a connection.
    func showPrivacyChoices() async -> Bool {
        do {
            try await ConsentForm.presentPrivacyOptionsForm(from: Self.presentingViewController)
        } catch {
            return false
        }
        // The ads already waiting were picked under the old answer. Swap them out.
        if hasStarted, ConsentInformation.shared.canRequestAds {
            [offline, revive, bonus, crate, chest].forEach { $0.replace() }
        }
        return true
    }

    // MARK: Starting up

    /// True once ads have been requested in this session.
    @ObservationIgnored private var hasStarted = false

    /// Begin loading every spot's ad. Called once consent and tracking are
    /// settled (see the header). Remove Ads buyers never load anything:
    /// they get every reward for free and never see an ad button.
    func startLoading() {
        guard !StoreManager.shared.hasPurchasedRemoveAds else { return }
        hasStarted = true
        offline.load()
        revive.load()
        bonus.load()
        crate.load()
        chest.load()
    }

    // MARK: Offers

    /// Call when an ad button comes on screen (its `.onAppear`). Records
    /// whether the ad was ready at that moment: an offer made while it's
    /// still "LOADING AD…" is a view we probably lost, and this is the only
    /// place that loss shows up.
    func logOffer(_ placement: AdPlacement) {
        Analytics.adOffered(placement: placement.rawValue, ready: isReady(placement))
    }

    // MARK: Showing

    /// Play this spot's ad. `onReward` runs only if AdMob says the player
    /// earned the reward; closing the ad early skips it.
    func show(_ placement: AdPlacement, onReward: @escaping () -> Void) {
        slot(for: placement).show(onReward: onReward)
    }

    // MARK: Retry timing

    /// How long to wait before trying again after `failures` failed loads
    /// in a row: 10s, 20s, 40s, 80s, 160s, then every 5 minutes.
    ///
    /// Before this existed a single failed load (no ad available, or the
    /// phone briefly offline) left its button stuck on "LOADING AD…" for the
    /// whole session. Backing off, rather than retrying at once, is what
    /// AdMob asks for: hammering it after a "no fill" doesn't make an ad
    /// appear sooner.
    nonisolated static func retryDelay(afterFailures failures: Int) -> TimeInterval {
        let doublings = max(0, min(failures - 1, 5))
        return min(10 * pow(2, Double(doublings)), 300)
    }

    /// A loaded rewarded ad is only good for about an hour; after that AdMob
    /// refuses to show it. Swap in a fresh one a little before that, so a
    /// tap on WATCH AD never lands on a dead ad.
    nonisolated static let refreshAfter: TimeInterval = 55 * 60

    // MARK: Presenting view controller

    /// The view controller to present from: the key window's root, walked
    /// up to whatever is showing on top of it. Presenting from the root
    /// while a sheet (Store, Settings) is up would fail, because UIKit lets
    /// a view controller present only one thing at a time.
    static var presentingViewController: UIViewController? {
        var top = UIApplication.shared
            .connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap { $0.windows }
            .first { $0.isKeyWindow }?
            .rootViewController
        while let presented = top?.presentedViewController {
            top = presented
        }
        return top
    }
}

// MARK: - Rewarded Slot

/// One ad spot's lifecycle: load → ready → shown → load the next one.
///
/// Think of it like a vending machine with one tray. `load()` fills the tray;
/// `show()` hands the ad over and leaves the tray empty; the next ad is
/// fetched once that one is closed. If filling the tray fails, it tries again
/// later on the `retryDelay` schedule instead of giving up for the session.
///
/// It's an NSObject because AdMob reports "closed" and "couldn't show"
/// through `FullScreenContentDelegate`, an Objective-C protocol.
@Observable
@MainActor
final class RewardedSlot: NSObject, FullScreenContentDelegate {

    /// True while an ad is loaded and can be shown right now.
    private(set) var isReady = false

    /// True from the tap until the ad is closed (or fails to show).
    private(set) var isShowing = false

    // Bookkeeping that no view needs to watch, hence @ObservationIgnored.
    @ObservationIgnored private let placement: AdPlacement
    @ObservationIgnored private let adUnitID: String
    @ObservationIgnored private var ad: RewardedAd?
    @ObservationIgnored private var isLoading = false
    @ObservationIgnored private var failedLoads = 0
    @ObservationIgnored private var retryTask: Task<Void, Never>?
    @ObservationIgnored private var refreshTask: Task<Void, Never>?

    init(_ placement: AdPlacement, adUnitID: String) {
        self.placement = placement
        self.adUnitID = adUnitID
        super.init()
    }

    // MARK: Loading

    /// Fill the tray, unless it's already full or a load is in flight.
    func load() {
        guard ad == nil, !isLoading else { return }
        isLoading = true
        retryTask?.cancel()

        Task {
            do {
                let loaded = try await RewardedAd.load(with: adUnitID, request: Request())
                // Hear about this ad closing or failing to show (the delegate
                // methods below), so the next one is fetched either way.
                loaded.fullScreenContentDelegate = self
                watchRevenue(of: loaded)
                ad = loaded
                isReady = true
                failedLoads = 0
                scheduleRefresh(of: loaded)
            } catch {
                failedLoads += 1
                // Report the first failure of a run only. While offline the
                // retries carry on every 5 minutes, and logging each one
                // would bury the chart in repeats of the same outage.
                if failedLoads == 1 {
                    Analytics.adFailed(placement: placement.rawValue, stage: "load",
                                       errorCode: (error as NSError).code)
                }
                scheduleRetry()
            }
            isLoading = false
        }
    }

    /// AdMob calls this when a view of this ad has earned money, with its
    /// estimated value. Only the amount, currency and placement are sent on;
    /// nothing about the player.
    ///
    /// AdMob may call it from a background thread, so the closure is marked
    /// @Sendable (safe to run anywhere): it copies the three values out of
    /// `AdValue` there, then hops to the main actor to log them.
    private func watchRevenue(of loaded: RewardedAd) {
        let placementName = placement.rawValue
        loaded.paidEventHandler = { @Sendable adValue in
            let value = adValue.value.doubleValue
            let currency = adValue.currencyCode
            let precision: String
            switch adValue.precision {
            case .estimated:         precision = "estimated"
            case .publisherProvided: precision = "publisher_provided"
            case .precise:           precision = "precise"
            default:                 precision = "unknown"
            }
            Task { @MainActor in
                Analytics.adRevenue(placement: placementName, value: value,
                                    currency: currency, precision: precision)
            }
        }
    }

    /// After a failed load, wait (longer each time) and try again.
    private func scheduleRetry() {
        let delay = AdManager.retryDelay(afterFailures: failedLoads)
        retryTask = Task {
            try? await Task.sleep(for: .seconds(delay))
            guard !Task.isCancelled else { return }
            load()
        }
    }

    /// If this ad is still sitting unshown when it's about to expire,
    /// throw it away and fetch a fresh one.
    private func scheduleRefresh(of loaded: RewardedAd) {
        refreshTask?.cancel()
        refreshTask = Task {
            try? await Task.sleep(for: .seconds(AdManager.refreshAfter))
            // `===` asks "is the tray still holding this exact ad?" If it was
            // shown in the meantime, there's nothing to refresh.
            guard !Task.isCancelled, ad === loaded else { return }
            replace()
        }
    }

    /// Throw away the ad that's waiting and fetch a fresh one.
    func replace() {
        ad = nil
        isReady = false
        load()
    }

    // MARK: Showing

    /// Hand the ad over. `onReward` runs only if the player watches long
    /// enough to earn the reward; AdMob decides that, not us.
    func show(onReward: @escaping () -> Void) {
        guard let ad, let presenter = AdManager.presentingViewController else { return }
        // Empty the tray first so the button can't be tapped twice.
        self.ad = nil
        isReady = false
        refreshTask?.cancel()
        isShowing = true
        Analytics.adStarted(placement: placement.rawValue)
        let placementName = placement.rawValue
        ad.present(from: presenter) {
            Analytics.adRewarded(placement: placementName)
            onReward()
        }
    }

    // MARK: FullScreenContentDelegate

    /// The player closed the ad (rewarded or not): fetch the next one.
    func adDidDismissFullScreenContent(_ ad: FullScreenPresentingAd) {
        isShowing = false
        load()
    }

    /// AdMob couldn't show the ad. The tray is already empty, so fetch a
    /// fresh one; without this the spot would sit on "LOADING AD…" for good.
    func ad(_ ad: FullScreenPresentingAd,
            didFailToPresentFullScreenContentWithError error: Error) {
        isShowing = false
        Analytics.adFailed(placement: placement.rawValue, stage: "show",
                           errorCode: (error as NSError).code)
        load()
    }
}
