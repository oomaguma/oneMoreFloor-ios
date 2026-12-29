//
//  ViewOnScreen.swift
//  oneMoreFloorTests
//
//  Puts a real SwiftUI screen in a window of its own, so a test can turn it and
//  fold it like a phone and then look at the SpriteKit scene inside.
//

import SpriteKit
import SwiftUI
@testable import oneMoreFloor

@MainActor final class ViewOnScreen<Scene: SKScene> {

    /// One way of holding a phone: how big the screen is, and its margins.
    struct Pose {
        let size: CGSize
        let margins: UIEdgeInsets
    }

    let window: UIWindow
    let host: UIHostingController<AnyView>

    init(_ view: some View, in pose: Pose) {
        host = UIHostingController(rootView: AnyView(view))
        window = UIWindow(frame: CGRect(origin: .zero, size: pose.size))
        window.rootViewController = host
        host.additionalSafeAreaInsets = pose.margins
        window.isHidden = false
    }

    /// The size and the margins arrive one after the other, as on a real phone.
    func turn(to pose: Pose) async throws {
        window.frame.size = pose.size
        window.layoutIfNeeded()
        host.additionalSafeAreaInsets = pose.margins
        try await settle()
    }

    func settle() async throws {
        window.layoutIfNeeded()
        try await Task.sleep(for: .milliseconds(300))
    }

    var scene: Scene? { find(in: host.view) }
    private func find(in view: UIView) -> Scene? {
        (view as? SKView)?.scene as? Scene ?? view.subviews.lazy.compactMap(find).first
    }
}

extension ViewOnScreen.Pose {
    static var closed: Self       { Self(size: CGSize(width: 466, height: 678), margins: UIEdgeInsets(top: 60, left: 0, bottom: 34, right: 0)) }
    static var closedOnSide: Self { Self(size: CGSize(width: 678, height: 466), margins: UIEdgeInsets(top: 0, left: 60, bottom: 21, right: 0)) }
    static var open: Self         { Self(size: CGSize(width: 951, height: 669), margins: UIEdgeInsets(top: 24, left: 0, bottom: 20, right: 0)) }
    static var openUpright: Self  { Self(size: CGSize(width: 669, height: 951), margins: UIEdgeInsets(top: 24, left: 0, bottom: 20, right: 0)) }

    /// Folds, unfolds and turns a Duo through every pose, starting from closed.
    static var tour: [Self] { [closedOnSide, closed, open, openUpright, closed, open, closedOnSide] }
}
