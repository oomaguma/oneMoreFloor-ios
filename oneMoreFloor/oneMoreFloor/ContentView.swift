// ContentView.swift
// The root router: decides whether the player sees the title screen,
// character select, or the game itself.

import SwiftUI

// MARK: - Root (router)

struct ContentView: View {
    @State private var selectedCharacter: CharacterClass? = {
        if let id = DungeonGame.savedCharacterID() {
            return CharacterClass.all.first(where: { $0.id == id })
        }
        return nil
    }()
    @State private var previousCharacter: CharacterClass? = nil
    @State private var showTitle = true
    // Set only when "Change Hero" is tapped mid-run (never for the title
    // screen's "New Hero"). Lets onSelect below tell the two flows apart:
    // a mid-run swap must preserve soul shards, prestige upgrades, deepest
    // floor ever, etc. via DungeonGame.changeCharacter(to:); a deliberate
    // "New Hero" from the title screen is the one place a full wipe is correct.
    @State private var pendingHeroSwap: DungeonGame? = nil

    var body: some View {
        // Every screen fills the whole display, on iPhone and iPad alike.
        // iPadTopInset only adds a little headroom on iPad (see below).
        // DuoFoldedFit only does anything on a folded iPhone Duo.
        router
            .modifier(IPadTopInset())
            .modifier(DuoFoldedFit())
    }

    /// No save and the tutorial has never started: the very first launch.
    /// (Players who saw the old text intro count as returning.)
    private var isFirstLaunch: Bool {
        selectedCharacter == nil
            && TutorialStep.current == .strike
            && !UserDefaults.standard.bool(forKey: "com.oneMoreFloor.seenIntro")
    }

    /// Which screen is up: title, game, or character select.
    @ViewBuilder private var router: some View {
        if showTitle {
            TitleScreenView(
                hasSave: selectedCharacter != nil,
                isFirstLaunch: isFirstLaunch,
                onPlay: {
                    // First launch: skip the picker and start as the Soldier,
                    // the balanced, easy-to-read class. Nothing to clear.
                    selectedCharacter = .soldier
                    Analytics.characterSelected(characterID: CharacterClass.soldier.id)
                    withAnimation(.easeInOut(duration: 0.35)) { showTitle = false }
                },
                onContinue: {
                    withAnimation(.easeInOut(duration: 0.35)) { showTitle = false }
                },
                onNewHero: {
                    // Remember the saved hero (if any) so the player can cancel
                    // back to it; the save is only cleared once a new hero is
                    // actually chosen (handled in onSelect below).
                    previousCharacter = selectedCharacter
                    selectedCharacter = nil
                    withAnimation(.easeInOut(duration: 0.35)) { showTitle = false }
                }
            )
            .transition(.opacity)
        } else if let character = selectedCharacter {
            GameView(character: character) { liveGame in
                liveGame.save()
                pendingHeroSwap  = liveGame
                previousCharacter = character
                selectedCharacter = nil
            }
        } else {
            CharacterSelectView(
                onCancel: previousCharacter != nil ? {
                    selectedCharacter = previousCharacter
                    previousCharacter = nil
                    pendingHeroSwap   = nil
                } : nil,
                onSelect: { newCharacter in
                    if let liveGame = pendingHeroSwap {
                        liveGame.changeCharacter(to: newCharacter)
                        liveGame.save()
                    } else if previousCharacter != nil {
                        DungeonGame.clearSave()
                    }
                    pendingHeroSwap   = nil
                    selectedCharacter = newCharacter
                    previousCharacter = nil
                    Analytics.characterSelected(characterID: newCharacter.id)
                },
                isDestructiveReset: pendingHeroSwap == nil
            )
        }
    }
}

// MARK: - iPad Top Inset
//
// The game hides the status bar. On iPhone the Dynamic Island still leaves a
// top safe area, so the HUD sits a comfortable distance from the edge. iPads
// have no notch, so with the status bar hidden the top safe area is 0 and
// the HUD would touch the screen's rounded top corner.
//
// safeAreaPadding adds that missing headroom on iPad only (the *regular*
// horizontal size class; iPhones in portrait are *compact*). Backgrounds
// that ignore the safe area still run to the very top edge.

private struct IPadTopInset: ViewModifier {
    @Environment(\.horizontalSizeClass) private var sizeClass

    func body(content: Content) -> some View {
        content.safeAreaPadding(.top, sizeClass == .regular ? 24 : 0)
    }
}
