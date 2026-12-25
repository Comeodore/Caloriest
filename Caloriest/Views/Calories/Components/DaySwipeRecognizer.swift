import SwiftUI
import UIKit

@MainActor
struct DaySwipeRecognizer: UIViewRepresentable {

    let onDrag: (CGFloat) -> Void
    let onSwipe: (Int) -> Void
    let onCancel: () -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(parent: self)
    }

    func makeUIView(context: Context) -> PassthroughAnchorView {
        let recognizer = UIPanGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.handlePan(_:)))
        recognizer.delegate = context.coordinator
        return PassthroughAnchorView(recognizer: recognizer)
    }

    func updateUIView(_ uiView: PassthroughAnchorView, context: Context) {
        context.coordinator.parent = self
    }

    static func dismantleUIView(_ uiView: PassthroughAnchorView, coordinator: Coordinator) {
        uiView.detachRecognizer()
    }

    @MainActor
    final class Coordinator: NSObject, UIGestureRecognizerDelegate {

        private static let minimumDistance: CGFloat = 60

        var parent: DaySwipeRecognizer

        init(parent: DaySwipeRecognizer) {
            self.parent = parent
        }

        @objc
        func handlePan(_ recognizer: UIPanGestureRecognizer) {
            let distance = recognizer.translation(in: recognizer.view).x
            switch recognizer.state {
            case .began, .changed:
                parent.onDrag(distance)
            case .ended:
                finish(distance: distance, speed: recognizer.velocity(in: recognizer.view).x)
            case .cancelled, .failed:
                parent.onCancel()
            default:
                break
            }
        }

        private func finish(distance: CGFloat, speed: CGFloat) {
            guard abs(distance) >= Self.minimumDistance || abs(speed) >= SwipeGeometry.flickSpeed,
                  distance * speed >= 0 else {
                parent.onCancel()
                return
            }
            parent.onSwipe(distance + speed < 0 ? 1 : -1)
        }

        func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
            guard let pan = gestureRecognizer as? UIPanGestureRecognizer else { return false }
            let velocity = pan.velocity(in: pan.view)
            return abs(velocity.x) > abs(velocity.y) * SwipeGeometry.sidewaysRatio
        }

        func gestureRecognizer(_ gestureRecognizer: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
            guard let host = gestureRecognizer.view else { return false }
            return !lands(touch, onRowsIn: host)
        }

        private func lands(_ touch: UITouch, onRowsIn view: UIView) -> Bool {
            if view is SwipeableRowsArea.AreaView {
                return view.bounds.contains(touch.location(in: view))
            }
            return view.subviews.contains { lands(touch, onRowsIn: $0) }
        }
    }
}

@MainActor
struct SwipeableRowsArea: UIViewRepresentable {

    final class AreaView: UIView {}

    func makeUIView(context _: Context) -> AreaView {
        let view = AreaView()
        view.isUserInteractionEnabled = false
        return view
    }

    func updateUIView(_: AreaView, context _: Context) {}
}
