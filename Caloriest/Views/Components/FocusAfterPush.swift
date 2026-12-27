import SwiftUI
import UIKit

extension View {

    func focusAfterPush(everyTime: Bool = false, _ focus: @escaping () -> Void) -> some View {
        modifier(FocusAfterPush(everyTime: everyTime, focus: focus))
    }
}

private struct FocusAfterPush: ViewModifier {

    let everyTime: Bool
    let focus: () -> Void

    @State private var isDone = false

    func body(content: Content) -> some View {
        content.background {
            TransitionEndReader {
                guard everyTime || !isDone else { return }
                isDone = true
                focus()
            }
            .allowsHitTesting(false)
        }
    }
}

private struct TransitionEndReader: UIViewControllerRepresentable {

    let onEnd: () -> Void

    func makeUIViewController(context _: Context) -> TransitionEndController {
        TransitionEndController()
    }

    func updateUIViewController(_ controller: TransitionEndController, context _: Context) {
        controller.onEnd = onEnd
    }
}

private final class TransitionEndController: UIViewController {

    var onEnd: () -> Void = {}

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        Task { @MainActor in
            self.onEnd()
        }
    }
}
