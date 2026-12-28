// ReviewPrompt.swift
// Decides whether it's OK to ask for an App Store review. GameView picks the
// moment (the camp right after a boss win) and shows Apple's dialog.

import Foundation

enum ReviewPrompt {

    // MARK: - The rule
    //
    // Once per app version. Apple shows its dialog at most 3 times a year per
    // player and never tells us whether it appeared, so asking after every boss
    // would burn through those chances in one evening. Once per version spreads
    // them out, and lets a player who skipped it rate a later, better version.

    static let versionKey = "com.oneMoreFloor.reviewAskedVersion"

    /// Pure (versions passed in), so the rule can be unit tested.
    static func shouldAsk(lastAskedVersion: String?, currentVersion: String) -> Bool {
        lastAskedVersion != currentVersion
    }

    // MARK: - With the stored version

    static func shouldAsk(defaults: UserDefaults = .standard) -> Bool {
        shouldAsk(lastAskedVersion: defaults.string(forKey: versionKey), currentVersion: currentVersion)
    }

    static func markAsked(defaults: UserDefaults = .standard) {
        defaults.set(currentVersion, forKey: versionKey)
    }

    private static var currentVersion: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
    }
}
