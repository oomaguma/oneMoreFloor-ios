// SceneSpot.swift
// Lets a full-screen SpriteKit scene know which part of the screen SwiftUI has
// left free for it, even while the phone turns or folds.

import SpriteKit
import SwiftUI

/// The free space, as an invisible view the scene can ask "where are you now?".
///
/// The obvious way is to measure the space in SwiftUI and pass the numbers on.
/// That went wrong when a Duo was folded or turned. The screen's size and its
/// margins change at slightly different moments, SwiftUI tries out a few sizes
/// on the way, and the last one it hands over isn't always the one it settles
/// on. The names moved and the painting didn't.
///
/// So nothing is handed over. The scene asks on every frame, and even if one
/// frame gets an odd answer, the next one puts it right.
final class SceneSpot {
    fileprivate(set) weak var marker: UIView?

    /// Where the free space is, in `view`'s own coordinates. nil until both are
    /// on screen.
    func area(in view: SKView?) -> CGRect? {
        guard let view, let marker, marker.window != nil, marker.window === view.window else { return nil }
        return marker.convert(marker.bounds, to: view)
    }
}

/// Put this where the free space is. It takes all the room it's given, shows
/// nothing, and lets taps through.
struct SceneSpotMarker: UIViewRepresentable {
    let spot: SceneSpot

    func makeUIView(context: Context) -> UIView {
        let view = UIView()
        view.isUserInteractionEnabled = false
        return view
    }

    func updateUIView(_ view: UIView, context: Context) { spot.marker = view }
}
