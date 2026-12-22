//
//  ScratchDefaults.swift
//  oneMoreFloorTests
//
//  A private, empty UserDefaults for one test.
//
//  The game stores its run save, codex, Hall of the Fallen and supply-crate
//  day in UserDefaults. Tests used to share the app's real one
//  (`UserDefaults.standard`), which caused two problems:
//    • Tests run in parallel, so one test's save could land in the middle of
//      another's (the old flaky SaveStateTests/restSiteChoiceSurvivesARelaunch).
//    • Clearing "the save" in a test cleared the real save on the simulator
//      the tests ran on, so every test run sent you back to New Hero.
//
//  Pass `scratchDefaults()` into `DungeonGame(character:defaults:)` instead.
//  Each test gets its own suite, named after the test itself, so parallel
//  tests can't collide. It's wiped when handed out, so every run starts
//  clean, and the name stays the same between runs, so old suites are reused
//  instead of piling up on the simulator.
//

import Foundation

// MARK: - Scratch defaults

/// Call it directly inside a `@Test`: `#function` is then the test's name.
/// Inside a helper it would be the helper's name, shared by every test that
/// calls it, so helpers take the defaults as a parameter instead.
func scratchDefaults(test: String = #function, file: String = #fileID) -> UserDefaults {
    let name = "oneMoreFloorTests.\(file).\(test)"
    let defaults = UserDefaults(suiteName: name)!
    defaults.removePersistentDomain(forName: name)
    return defaults
}
