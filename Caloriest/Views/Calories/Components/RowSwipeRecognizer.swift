import OSLog
import SwiftUI
import UIKit

@MainActor
struct RowSwipeRecognizer: UIViewRepresentable {

    let onChanged: (CGFloat) -> Void
    let onEnded: (CGFloat, CGFloat) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(onChanged: onChanged, onEnded: onEnded)
    }

    func makeUIView(context: Context) -> UIView {
        let view = UIView()
        view.backgroundColor = .clear
        let recognizer = UIPanGestureRecognizer(
            target: context.coordinator,
            action: #selector(Coordinator.handlePan(_:))
        )
        recognizer.delegate = context.coordinator
        view.addGestureRecognizer(recognizer)
        return view
    }

    func updateUIView(_ uiView: UIView, context: Context) {
        context.coordinator.onChanged = onChanged
        context.coordinator.onEnded = onEnded
    }

    @MainActor
    final class Coordinator: NSObject, UIGestureRecognizerDelegate {

        private static let logger: Logger = .caloriest(.diarySwipe)

        var onChanged: (CGFloat) -> Void
        var onEnded: (CGFloat, CGFloat) -> Void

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
                lockEnclosingScroll(from: recognizer.view)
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

        private func lockEnclosingScroll(from view: UIView?) {
            var ancestor = view?.superview
            while let current = ancestor {
                if let scrollView = current as? UIScrollView {
                    scrollView.isScrollEnabled = false
                    lockedScrollView = scrollView
                    Self.logger.info("[Diary] RowSwipe lockScroll")
                    return
                }
                ancestor = current.superview
            }
        }

        private func unlockEnclosingScroll() {
            guard let scrollView = lockedScrollView else { return }
            scrollView.isScrollEnabled = true
            lockedScrollView = nil
            Self.logger.info("[Diary] RowSwipe unlockScroll")
        }

        func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
            guard let pan = gestureRecognizer as? UIPanGestureRecognizer else { return false }
            let velocity = pan.velocity(in: pan.view)
            let horizontal = abs(velocity.x) > abs(velocity.y)
            Self.logger.info("[Diary] RowSwipe begin horizontal=\(horizontal, privacy: .public)")
            return horizontal
        }

        func gestureRecognizer(
            _ gestureRecognizer: UIGestureRecognizer,
            shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer
        ) -> Bool {
            !isScrollViewPan(otherGestureRecognizer)
        }

        private func isScrollViewPan(_ recognizer: UIGestureRecognizer) -> Bool {
            recognizer is UIPanGestureRecognizer && recognizer.view is UIScrollView
        }
    }
}

struct DeletePressBrightnessStyle: ButtonStyle {

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .colorMultiply(Color(white: configuration.isPressed ? 0.9 : 1.0))
            .animation(.easeInOut(duration: AppMotion.Duration.deleteBrightness), value: configuration.isPressed)
    }
}
