import Foundation
import PostHog

// Single place that owns all PostHog calls.
// Replace projectToken with your key from posthog.com → Project Settings.
enum Analytics {

    static let projectToken = "phc_E2cJgzTk5jWWEJrE1B8zp2tKyaMYJHySYnT29jyWJh4"
    private static let host = "https://us.i.posthog.com"

    /// Whether PostHog is running. Off until `setup()` says otherwise, and off for good
    /// where we keep no statistics. Every event passes `capture`, which checks this, so
    /// the rest of the game can report things without knowing where the player is.
    private(set) static var isOn = false

    /// Starts PostHog, except in Europe (StatisticsRegion has the list and the reason).
    /// There it's never touched at all, and what an older version of the game may have
    /// left on the phone is deleted: 2.0.0 ran statistics everywhere.
    static func setup() {
        guard StatisticsRegion.allowsStatistics(region: Locale.current.region?.identifier,
                                                timeZone: TimeZone.current.identifier) else {
            forgetPlayer()
            return
        }
        let config = PostHogConfig(projectToken: projectToken, host: host)
        PostHogSDK.shared.setup(config)
        isOn = true
    }

    /// Deletes PostHog's files: the random ID and any events that were never sent.
    ///
    /// PostHog has no way to do this without starting up first, which is just what we
    /// don't want. So we remove its folder ourselves. It sits in Application Support,
    /// under the app's own identifier, and is named after our project token.
    static func forgetPlayer(in appFolder: URL? = nil) {
        let files = FileManager.default
        guard let folder = appFolder ?? files.urls(for: .applicationSupportDirectory, in: .userDomainMask).first?
            .appendingPathComponent(Bundle.main.bundleIdentifier ?? "") else { return }
        let contents = (try? files.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []
        for item in contents where item.lastPathComponent == projectToken
            || item.lastPathComponent.hasPrefix("posthog.") {
            try? files.removeItem(at: item)
        }
    }

    // MARK: - Session

    static func appLaunched() {
        capture("app_launched")
    }

    // MARK: - Progression

    static func bossDefeated(floor: Int, zone: String, bossName: String) {
        capture("boss_defeated", properties: [
            "floor": floor,
            "stage": DungeonGame.stageLabel(floor: floor),
            "zone": zone,
            "boss_name": bossName
        ])
    }

    static func zoneUnlocked(zoneID: String, zoneName: String) {
        capture("zone_unlocked", properties: [
            "zone_id": zoneID,
            "zone_name": zoneName
        ])
    }

    /// `isFirstDeath`: the first death this player has ever had. Filter on it
    /// to see where new players' first runs end (the first-boss wall).
    static func heroDied(floor: Int, deepestEver: Int, isFirstDeath: Bool) {
        capture("hero_died", properties: [
            "floor": floor,
            "stage": DungeonGame.stageLabel(floor: floor),
            "deepest_floor_ever": deepestEver,
            "is_first_death": isFirstDeath
        ])
    }

    // Journeys. Only which hero and how many: the story itself stays on the phone.

    static func journeyFinished(heroID: String, finished: Int, isFirstTime: Bool) {
        capture("journey_finished", properties: [
            "hero": heroID,
            "heroes_finished": finished,
            "is_first_time": isFirstTime
        ])
    }

    /// The number that matters: does finishing one hero make people start another?
    static func heroStartedAfterEnding(heroID: String, finished: Int) {
        capture("hero_started_after_ending", properties: ["hero": heroID, "heroes_finished": finished])
    }

    static func runStarted(mode: RunMode, heroID: String, floor: Int) {
        capture("run_started", properties: ["mode": mode.rawValue, "hero": heroID, "floor": floor])
    }

    static func prestigeCompleted(shardsEarned: Int, totalShards: Int, deepestFloor: Int) {
        capture("prestige", properties: [
            "shards_earned": shardsEarned,
            "total_shards": totalShards,
            "deepest_floor": deepestFloor
        ])
    }

    // MARK: - Economy

    /// `levelsBought` is more than 1 when the player held the button down: a
    /// hold sends one event, so to count levels sold, sum this property
    /// instead of counting events.
    static func upgradePurchased(id: String, name: String, newLevel: Int, levelsBought: Int) {
        capture("upgrade_purchased", properties: [
            "upgrade_id": id,
            "upgrade_name": name,
            "new_level": newLevel,
            "levels_bought": levelsBought
        ])
    }

    static func prestigeUpgradePurchased(id: String, name: String, newLevel: Int) {
        capture("prestige_upgrade_purchased", properties: [
            "upgrade_id": id,
            "upgrade_name": name,
            "new_level": newLevel
        ])
    }

    static func questClaimed(title: String, rewardGold: Int) {
        capture("quest_claimed", properties: [
            "quest_title": title,
            "reward_gold": rewardGold
        ])
    }

    static func itemDropped(rarity: String, slot: String) {
        capture("item_dropped", properties: [
            "rarity": rarity,
            "slot": slot
        ])
    }

    // MARK: - Monetisation

    static func iapPurchased(productID: String) {
        capture("iap_purchased", properties: ["product_id": productID])
    }

    static func offlineSummaryShown(goldEarned: Int, floorsCleared: Int,
                                    deaths: Int, durationSeconds: Double,
                                    goldDoubled: Bool) {
        capture("offline_summary_shown", properties: [
            "gold_earned": goldEarned,
            "floors_cleared": floorsCleared,
            "deaths": deaths,
            "duration_hours": round(durationSeconds / 3600 * 10) / 10,
            "gold_doubled": goldDoubled
        ])
    }

    static func offlineGoldDoubled(goldEarned: Int) {
        capture("offline_gold_doubled", properties: ["gold_earned": goldEarned])
    }

    // MARK: - Ads
    //
    // One funnel per placement ("offline", "revive", "bonus"; see AdPlacement):
    //   ad_offered → ad_started → ad_rewarded
    // plus ad_failed for what went wrong and ad_revenue for what each view
    // earned. Break any of them down by `placement` in PostHog. Only game
    // facts go out: no ad IDs, no device IDs, nothing about the player.

    /// An ad button came on screen. `ready` is false when it showed
    /// "LOADING AD…" instead: that share is views lost to slow or failed loads.
    static func adOffered(placement: String, ready: Bool) {
        capture("ad_offered", properties: ["placement": placement, "ready": ready])
    }

    /// The player tapped the button and the ad began to show.
    static func adStarted(placement: String) {
        capture("ad_started", properties: ["placement": placement])
    }

    /// The player watched long enough to earn the reward.
    static func adRewarded(placement: String) {
        capture("ad_rewarded", properties: ["placement": placement])
    }

    /// An ad failed to load (`stage` "load", first failure of a run only)
    /// or failed to show after a tap ("show"). `error_code` is AdMob's code;
    /// 1 (no fill) and 2 (network) are the usual ones.
    static func adFailed(placement: String, stage: String, errorCode: Int) {
        capture("ad_failed", properties: ["placement": placement, "stage": stage, "error_code": errorCode])
    }

    /// AdMob's estimate of what one view earned, in `currency` (not micros).
    /// Only arrives if impression-level ad revenue is switched on in AdMob.
    static func adRevenue(placement: String, value: Double, currency: String, precision: String) {
        capture("ad_revenue", properties: [
            "placement": placement,
            "value": value,
            "currency": currency,
            "precision": precision
        ])
    }

    // MARK: - Onboarding

    static func characterSelected(characterID: String) {
        capture("character_selected", properties: ["character_id": characterID])
    }

    /// The first-session tutorial finished (first camp resolved). Compare against
    /// character_selected to see how many new players make it through.
    static func tutorialCompleted() {
        capture("tutorial_completed")
    }

    /// Each step of the first-session tutorial as the player reaches it. Line
    /// these up in a PostHog funnel (strike → greed → at_risk → first_camp →
    /// tutorial_completed) to see exactly where new players drop off.
    static func tutorialStepReached(_ step: String) {
        capture("tutorial_step", properties: ["step": step])
    }

    // MARK: - Push Your Luck (rest sites + hordes)

    /// The core decision of the game: at a camp, did the player bank or push?
    /// `choice` is "rest" or "descend". Greed and pot tell us how
    /// brave players are — if nobody ever descends, the gamble isn't tempting.
    static func restSiteChoice(_ choice: String, floor: Int, greed: Double, pot: Int) {
        capture("rest_site_choice", properties: [
            "choice": choice,
            "floor": floor,
            "greed": round(greed * 10) / 10,
            "pot": pot
        ])
    }

    /// The horde card: "stand", "hide", or "auto_hide" when AUTO let it pass. If
    /// nearly everyone hides, the reward isn't worth the risk.
    static func hordeChoice(_ choice: String, floor: Int, greed: Double) {
        capture("horde_choice", properties: ["choice": choice, "floor": floor, "greed": round(greed * 10) / 10])
    }

    /// How a horde went. Most should end around 5 to 7 waves.
    static func hordeEnded(overrun: Bool, waves: Int, kills: Int, floor: Int, shards: Int) {
        capture("horde_ended", properties: ["overrun": overrun, "waves": waves, "kills": kills,
                                            "floor": floor, "shards": shards])
    }

    // MARK: - Notifications

    /// One of our notification soft asks appeared. `source` says which:
    /// "offline_death" (the offline summary after a hero died while away) or
    /// "away_hint" (the coach bubble about climbing while away; before 2.1.0 it
    /// was part of the AUTO hint and sent "auto_hint").
    static func notificationAskShown(source: String) {
        capture("notification_ask_shown", properties: ["source": source])
    }

    /// The player tapped NOTIFY ME, and what they then said to iOS's dialog.
    static func notificationAskAnswered(granted: Bool) {
        capture("notification_ask_answered", properties: ["granted": granted])
    }

    // MARK: - Retention pass (first session → day 1)

    /// The first upgrade this install ever bought. Answers "did the SPEND YOUR
    /// GOLD hint work?" and "how deep were they when they got it?"
    static func firstUpgradeBought(id: String, deepestEver: Int) {
        capture("first_upgrade_bought", properties: ["upgrade_id": id, "deepest_floor_ever": deepestEver])
    }

    /// A one-time coach hint (Onboarding/Hints.swift) finished. `byAction`
    /// is true when the player did the thing it taught, false for GOT IT;
    /// `wasShown` is false when they figured it out before it ever appeared.
    static func hintFinished(_ hint: String, byAction: Bool, wasShown: Bool) {
        capture("hint_finished", properties: ["hint": hint, "by_action": byAction, "was_shown": wasShown])
    }

    /// The daily supply crate was opened.
    static func supplyCrateClaimed(gold: Int, deepestEver: Int) {
        capture("supply_crate_claimed", properties: ["gold": gold, "deepest_floor_ever": deepestEver])
    }

    /// The app went to the background: where the session ended. Pair with
    /// app_launched to see how far a first session gets before the player leaves.
    static func sessionEnded(floor: Int, deepestEver: Int, tutorialStep: String) {
        capture("session_ended", properties: [
            "floor": floor,
            "deepest_floor_ever": deepestEver,
            "tutorial_step": tutorialStep
        ])
    }

    // MARK: - Hall of the Fallen

    /// The player opened the share sheet for a bottle in the cellar.
    static func bottleShareTapped(deepestFloor: Int) {
        capture("bottle_share_tapped", properties: ["deepest_floor": deepestFloor])
    }

    /// The player opened the share sheet for a tombstone. ShareLink doesn't
    /// report whether they actually sent it, so this counts intent, not sends.
    /// `source` is "game_over" or "hall".
    static func fallShareTapped(source: String, floor: Int) {
        capture("fall_share_tapped", properties: [
            "source": source,
            "floor": floor
        ])
    }

    /// We asked iOS to show the review dialog. Apple doesn't say whether it
    /// appeared or what the player did, so this counts asks, not reviews.
    static func reviewRequested(floor: Int) {
        capture("review_requested", properties: ["floor": floor])
    }

    // MARK: - Private

    private static func capture(_ event: String, properties: [String: Any]? = nil) {
        guard isOn else { return }
        PostHogSDK.shared.capture(event, properties: properties)
    }
}
