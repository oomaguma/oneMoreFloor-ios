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
    // screen's "New Hero", which only shows when there's no save). The running
    // game makes the switch itself, so everything the last hero had goes safely
    // into the vault. Erasing it all is a separate, deliberate button in Settings.
    @State private var pendingHeroSwap: DungeonGame? = nil

    var body: some View {
        // Every screen fills the whole display, on iPhone and iPad alike.
        // iPadTopInset only adds a little headroom on iPad (see below).
        // DuoFoldedFit only does anything on a folded iPhone Duo.
        router
            .modifier(IPadTopInset())
            .modifier(DuoFoldedFit())
            // Settings > ERASE PROGRESS. The running game has to go away along
            // with its save, or it would just save itself again on the way out.
            .onReceive(NotificationCenter.default.publisher(for: .eraseProgress)) { _ in
                selectedCharacter = nil
                previousCharacter = nil
                pendingHeroSwap   = nil
                DungeonGame.clearSave()
                withAnimation(.easeInOut(duration: 0.35)) { showTitle = true }
            }
    }

    /// Which screen is up: title, game, or character select.
    @ViewBuilder private var router: some View {
        if showTitle {
            TitleScreenView(
                hasSave: selectedCharacter != nil,
                onContinue: {
                    withAnimation(.easeInOut(duration: 0.35)) { showTitle = false }
                },
                onNewHero: {
                    // Only offered when there's no save, so there's nothing to clear.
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
                    }
                    pendingHeroSwap   = nil
                    selectedCharacter = newCharacter
                    previousCharacter = nil
                    Analytics.characterSelected(characterID: newCharacter.id)
                },
                currentHeroID: previousCharacter?.id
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
