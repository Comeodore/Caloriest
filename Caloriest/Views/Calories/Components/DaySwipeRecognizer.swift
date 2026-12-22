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
        let view = PassthroughAnchorView(recognizer: recognizer)
        context.coordinator.anchorView = view
        return view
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
        private static let minimumSpeed: CGFloat = 500

        var parent: DaySwipeRecognizer
        weak var anchorView: PassthroughAnchorView?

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
            guard abs(distance) >= Self.minimumDistance || abs(speed) >= Self.minimumSpeed,
                  distance * speed >= 0 else {
                parent.onCancel()
                return
            }
            parent.onSwipe(distance < 0 ? 1 : -1)
        }

        func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
            guard let pan = gestureRecognizer as? UIPanGestureRecognizer,
                  let host = pan.view,
                  let anchor = anchorView, anchor.window != nil,
                  anchor.bounds.contains(pan.location(in: anchor)) else { return false }
            let velocity = pan.velocity(in: host)
            guard abs(velocity.x) > abs(velocity.y) * 1.5 else { return false }
            return !startsOnSwipeableRow(pan, in: host)
        }

        private func startsOnSwipeableRow(_ pan: UIPanGestureRecognizer, in host: UIView) -> Bool {
            var view = host.hitTest(pan.location(in: host), with: nil)
            while let current = view, current !== host {
                if current.gestureRecognizers?.contains(where: { $0 is UIPanGestureRecognizer }) == true { return true }
                view = current.superview
            }
            return false
        }
    }
}
