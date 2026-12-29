// DuoDevice.swift
// Answers one question: is this a foldable iPhone Duo?

import CoreGraphics
import Foundation
import SwiftUI

enum DuoDevice {

    // MARK: - Model check
    //
    // Why the model ID and not the screen size: a portrait-locked app on an
    // unfolded, sideways Duo is squeezed into a narrow strip, and iOS reports
    // that strip as the whole screen. The size can't tell us we're on a Duo
    // until we've already unlocked rotation. The model ID always can.
    //
    // A future Duo will have a new ID. Until it's added here, it simply
    // behaves like every other iPhone: portrait only, no bottle.

    private static let duoModels: Set<String> = ["iPhone19,4"]

    /// Constant for the life of the app, so it's worked out once.
    static let isCurrent: Bool = isDuo(model: currentModel)

    static func isDuo(model: String) -> Bool { duoModels.contains(model) }

    private static var currentModel: String {
        // The simulator reports the Mac's chip as its hardware, and passes
        // the pretend phone's model in the environment instead.
        if let simulated = ProcessInfo.processInfo.environment["SIMULATOR_MODEL_IDENTIFIER"] {
            return simulated
        }
        // uname() fills a C struct; `machine` is a fixed-size buffer of
        // characters like "iPhone19,4" followed by zeros.
        var info = utsname()
        uname(&info)
        return withUnsafeBytes(of: &info.machine) { buffer in
            String(decoding: buffer.prefix(while: { $0 != 0 }), as: UTF8.self)
        }
    }

    // MARK: - When the bottle shows

    /// True for a Duo's inner screen held sideways (951 × 669 pt). The folded
    /// outer screen is only 678 pt on its long side, so it never qualifies.
    static func showsBottle(in size: CGSize, isDuo: Bool = isCurrent) -> Bool {
        isDuo && size.width > size.height && size.width >= 800
    }

    /// True for a Duo that's closed and held sideways (678 × 466 pt), measured
    /// on the whole game or on just its arena. The lower limit matters for the
    /// arena: closed and upright it's 466 pt wide, and with enough rows under
    /// it, it can also end up wider than it is tall.
    static func isFoldedSideways(in size: CGSize, isDuo: Bool = isCurrent) -> Bool {
        isDuo && size.width > size.height && size.width >= 500 && size.width < 800
    }

    /// Every pose where a phone-sized HUD would cover the fighters: beside the
    /// bottle, and the closed Duo either way up (it's 466 pt wide upright,
    /// far narrower than any unfolded pose). Works for the whole game or just
    /// its arena, so the HUD and the scene always agree.
    static func needsCompactHUD(in size: CGSize, isDuo: Bool = isCurrent) -> Bool {
        guard isDuo else { return false }
        return size.width < 500
            || showsBottle(in: size, isDuo: isDuo)
            || isFoldedSideways(in: size, isDuo: isDuo)
    }

    /// The part of a dungeon scene the fighters use. Beside the bottle that's
    /// the right half: the backdrop still fills the whole scene, so both
    /// halves are one room. Everywhere else it's the full scene.
    static func fightArea(in size: CGSize, isDuo: Bool = isCurrent) -> CGRect {
        guard showsBottle(in: size, isDuo: isDuo) else { return CGRect(origin: .zero, size: size) }
        return CGRect(x: size.width / 2, y: 0, width: size.width / 2, height: size.height)
    }
}

// MARK: - Compact HUD switch

extension EnvironmentValues {
    /// True on a Duo that's closed, or open with the bottle showing. Both are
    /// much shorter than a phone, so the battle HUD reads this and shrinks to
    /// leave the fighters in plain view. GameView sets it
    /// (DuoDevice.needsCompactHUD).
    @Entry var isCompactHUD = false

    /// True only for the closed, sideways Duo. It has even less height than
    /// the space beside the bottle, but more width, so a few rows sit next to
    /// each other and pop-up cards shrink (see overlayCardWidth).
    @Entry var isFoldedSideways = false
}
