import SwiftUI
import UIKit

@MainActor
struct TouchOutsideRecognizer: UIViewRepresentable {

    let onTouch: () -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(onTouch: onTouch)
    }

    func makeUIView(context: Context) -> PassthroughAnchorView {
        let recognizer = TouchDownRecognizer(
            target: context.coordinator,
            action: #selector(Coordinator.handleTouch(_:))
        )
        recognizer.delegate = context.coordinator
        let view = PassthroughAnchorView(recognizer: recognizer)
        context.coordinator.anchorView = view
        return view
    }

    func updateUIView(_: PassthroughAnchorView, context: Context) {
        context.coordinator.onTouch = onTouch
    }

    static func dismantleUIView(_ uiView: PassthroughAnchorView, coordinator _: Coordinator) {
        uiView.detachRecognizer()
    }

    @MainActor
    final class Coordinator: NSObject, UIGestureRecognizerDelegate {

        var onTouch: () -> Void
        weak var anchorView: PassthroughAnchorView?

        init(onTouch: @escaping () -> Void) {
            self.onTouch = onTouch
        }

        @objc
        func handleTouch(_ recognizer: UIGestureRecognizer) {
            if recognizer.state == .began { onTouch() }
        }

        func gestureRecognizer(_: UIGestureRecognizer, shouldReceive touch: UITouch) -> Bool {
            guard let anchorView else { return false }
            return !anchorView.bounds.contains(touch.location(in: anchorView))
        }

        func gestureRecognizer(
            _: UIGestureRecognizer,
            shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer
        ) -> Bool {
            other is UIPanGestureRecognizer
        }

        func gestureRecognizer(
            _: UIGestureRecognizer,
            shouldBeRequiredToFailBy other: UIGestureRecognizer
        ) -> Bool {
            !(other is UIPanGestureRecognizer)
        }
    }
}

private final class TouchDownRecognizer: UIGestureRecognizer {

    override func canBePrevented(by _: UIGestureRecognizer) -> Bool {
        false
    }

    override func touchesBegan(_: Set<UITouch>, with _: UIEvent) {
        if state == .possible { state = .began }
    }

    override func touchesEnded(_: Set<UITouch>, with _: UIEvent) {
        state = .ended
    }

    override func touchesCancelled(_: Set<UITouch>, with _: UIEvent) {
        state = .cancelled
    }
}
