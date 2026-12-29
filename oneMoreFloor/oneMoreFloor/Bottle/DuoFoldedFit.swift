// DuoFoldedFit.swift
// Fits the game around the camera on a *folded* iPhone Duo.
//
// The outer screen has a round camera in one corner, and iOS reserves a
// full-length margin along that side:
//
//   • Upright (466 × 678): that margin left a dark strip down the side. We
//     take the full width and start the HUD below the camera instead, like
//     any other iPhone.
//   • Sideways (678 × 466): there's width to spare, so the margin holds the
//     tabs, stood on end clear of the camera (`TabRail` in GameTabBar.swift).
//     All this adds is a little headroom. The battle HUD does the rest of the
//     fitting itself (see `isFoldedSideways` in DuoDevice.swift).

import SwiftUI

struct DuoFoldedFit: ViewModifier {

    /// Clears the corner camera, which ends 66 pt from the top.
    private static let cameraClearance: CGFloat = 70

    /// Keeps the sideways HUD off the screen's rounded top edge.
    private static let sidewaysHeadroom: CGFloat = 10

    func body(content: Content) -> some View {
        // Never changes while the app runs, so every other device skips all
        // of this and keeps exactly the layout it had.
        if DuoDevice.isCurrent {
            GeometryReader { proxy in
                fit(content, screen: CGSize(
                    width: proxy.size.width + proxy.safeAreaInsets.leading + proxy.safeAreaInsets.trailing,
                    height: proxy.size.height + proxy.safeAreaInsets.top + proxy.safeAreaInsets.bottom))
            }
            .background(Theme.Palette.abyss.ignoresSafeArea())
        } else {
            content
        }
    }

    /// One chain of modifiers whose *values* change, rather than an if/else
    /// between layouts: swapping views would restart the game on every fold.
    private func fit(_ content: Content, screen: CGSize) -> some View {
        let folded   = max(screen.width, screen.height) < 800
        let upright  = folded && screen.height >= screen.width
        let sideways = folded && !upright
        return content
            .safeAreaPadding(.top, upright ? Self.cameraClearance : (sideways ? Self.sidewaysHeadroom : 0))
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .ignoresSafeArea(.container, edges: upright ? .horizontal : [])
    }
}
