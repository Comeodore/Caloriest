import OSLog
import SwiftUI
import UIKit

@MainActor
struct PassthroughRowSwipeRecognizer: UIViewRepresentable {

    let onChanged: (CGFloat) -> Void
    let onEnded: (CGFloat, CGFloat) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(onChanged: onChanged, onEnded: onEnded)
    }

    func makeUIView(context: Context) -> PassthroughAnchorView {
        let recognizer = UIPanGestureRecognizer(
            target: context.coordinator,
            action: #selector(Coordinator.handlePan(_:))
        )
        recognizer.delegate = context.coordinator
        let view = PassthroughAnchorView(recognizer: recognizer)
        context.coordinator.anchorView = view
        return view
    }

    func updateUIView(_ uiView: PassthroughAnchorView, context: Context) {
        context.coordinator.onChanged = onChanged
        context.coordinator.onEnded = onEnded
    }

    static func dismantleUIView(_ uiView: PassthroughAnchorView, coordinator: Coordinator) {
        uiView.detachRecognizer()
    }

    @MainActor
    final class Coordinator: NSObject, UIGestureRecognizerDelegate {

        private static let logger: Logger = .caloriest(.recipe)

        var onChanged: (CGFloat) -> Void
        var onEnded: (CGFloat, CGFloat) -> Void
        weak var anchorView: PassthroughAnchorView?

        private weak var lockedScrollView: UIScrollView?

        init(onChanged: @escaping (CGFloat) -> Void, onEnded: @escaping (CGFloat, CGFloat) -> Void) {
            self.onChanged = onChanged
            self.onEnded = onEnded
        }

        @objc
        func handlePan(_ recognizer: UIPanGestureRecognizer) {
            let translationX = recognizer.translation(in: recognizer.view).x
            switch recognizer.state {
            case .began:
                lockEnclosingScroll()
                onChanged(translationX)
            case .changed:
                onChanged(translationX)
            case .ended, .cancelled, .failed:
                unlockEnclosingScroll()
                let velocityX = recognizer.velocity(in: recognizer.view).x
                onEnded(translationX, velocityX)
            default:
                break
            }
        }

        private func lockEnclosingScroll() {
            var ancestor = anchorView?.superview
            while let current = ancestor {
                if let scrollView = current as? UIScrollView {
                    scrollView.isScrollEnabled = false
                    lockedScrollView = scrollView
                    Self.logger.info("[Recipe] RowSwipe lockScroll")
                    return
                }
                ancestor = current.superview
            }
        }

        private func unlockEnclosingScroll() {
            guard let scrollView = lockedScrollView else { return }
            scrollView.isScrollEnabled = true
            lockedScrollView = nil
            Self.logger.info("[Recipe] RowSwipe unlockScroll")
        }

        func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
            guard let pan = gestureRecognizer as? UIPanGestureRecognizer else { return false }
            guard let anchor = anchorView, anchor.window != nil else { return false }
            let locationInAnchor = pan.location(in: anchor)
            guard anchor.bounds.insetBy(dx: -2, dy: -2).contains(locationInAnchor) else { return false }
            let velocity = pan.velocity(in: pan.view)
            let horizontal = abs(velocity.x) > abs(velocity.y)
            Self.logger.info("[Recipe] RowSwipe begin horizontal=\(horizontal, privacy: .public)")
            return horizontal
        }

        func gestureRecognizer(
            _ gestureRecognizer: UIGestureRecognizer,
            shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer
        ) -> Bool {
            !(otherGestureRecognizer is UIPanGestureRecognizer && otherGestureRecognizer.view is UIScrollView)
        }
    }
}

@MainActor
final class PassthroughAnchorView: UIView {

    private let recognizer: UIPanGestureRecognizer
    private weak var hostView: UIView?

    init(recognizer: UIPanGestureRecognizer) {
        self.recognizer = recognizer
        super.init(frame: .zero)
        isUserInteractionEnabled = false
        backgroundColor = .clear
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        guard window != nil else {
            detachRecognizer()
            return
        }
        guard hostView == nil else { return }
        guard let target = recognizerHostCandidate() else { return }
        target.addGestureRecognizer(recognizer)
        hostView = target
    }

    func detachRecognizer() {
        hostView?.removeGestureRecognizer(recognizer)
        hostView = nil
    }

    private func recognizerHostCandidate() -> UIView? {
        var ancestor = superview
        var fallback = superview
        while let current = ancestor {
            if current is UIScrollView {
                return current
            }
            fallback = current
            ancestor = current.superview
        }
        return fallback
    }
}
