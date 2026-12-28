//
//  AppDelegate.swift
//  One More Floor
//
//  Created by Joshua Myers on 5/20/26.
//

import UIKit

@main
class AppDelegate: UIResponder, UIApplicationDelegate {



    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?) -> Bool {
        Analytics.setup()
        Analytics.appLaunched()
        // Notification permission is no longer asked at launch — GameView offers
        // it the first time the hero dies while the player is away.
        // Game Center sign-in isn't started here either: for a signed-out
        // player it's a full-screen sheet before they've tapped anything.
        // GameViewController starts it after the ad-consent / tracking prompts,
        // which wait for the end of the first-session tutorial.
        // Start loading the sound players now (on their own queue), so they're
        // ready long before the first sword swing instead of hitching it.
        _ = SoundManager.shared
        return true
    }

    // MARK: - Orientation

    /// The app-wide limit. Info.plist has to list landscape or an unfolded
    /// Duo won't lay the app out sideways, but the plist can't say "Duo only".
    /// So every other iPhone is held to portrait here, full-screen ads
    /// included. iPad keeps what its own plist entry says.
    func application(_ application: UIApplication,
                     supportedInterfaceOrientationsFor window: UIWindow?) -> UIInterfaceOrientationMask {
        if DuoDevice.isCurrent { return .all }
        if UIDevice.current.userInterfaceIdiom == .phone { return .portrait }
        return application.supportedInterfaceOrientations(for: window)
    }

    // MARK: UISceneSession Lifecycle

    func application(_ application: UIApplication, configurationForConnecting connectingSceneSession: UISceneSession, options: UIScene.ConnectionOptions) -> UISceneConfiguration {
        // Called when a new scene session is being created.
        // Use this method to select a configuration to create the new scene with.
        return UISceneConfiguration(name: "Default Configuration", sessionRole: connectingSceneSession.role)
    }

    func application(_ application: UIApplication, didDiscardSceneSessions sceneSessions: Set<UISceneSession>) {
        // Called when the user discards a scene session.
        // If any sessions were discarded while the application was not running, this will be called shortly after application:didFinishLaunchingWithOptions.
        // Use this method to release any resources that were specific to the discarded scenes, as they will not return.
    }


}

