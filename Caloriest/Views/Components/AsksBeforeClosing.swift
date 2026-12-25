import SwiftUI
import UIKit

extension View {

    func asksBeforeClosing(
        _ hasUnsavedWork: @autoclosure @escaping () -> Bool,
        onAttempt: @escaping () -> Void
    ) -> some View {
        interactiveDismissDisabled(hasUnsavedWork())
            .background(SheetCloseGuard(hasUnsavedWork: hasUnsavedWork, onAttempt: onAttempt))
    }
}

private struct SheetCloseGuard: UIViewControllerRepresentable {

    let hasUnsavedWork: () -> Bool
    let onAttempt: () -> Void

    func makeUIViewController(context: Context) -> SheetCloseGuardController {
        SheetCloseGuardController()
    }

    func updateUIViewController(_ controller: SheetCloseGuardController, context: Context) {
        controller.relay.hasUnsavedWork = hasUnsavedWork
        controller.relay.onAttempt = onAttempt
    }

    static func dismantleUIViewController(_ controller: SheetCloseGuardController, coordinator: ()) {
        controller.disconnect()
    }
}

private final class SheetCloseGuardController: UIViewController {

    let relay = SheetCloseRelay()
    private weak var connected: UIPresentationController?

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        connect()
    }

    func disconnect() {
        guard let connected, connected.delegate === relay else { return }
        connected.delegate = relay.next
        self.connected = nil
    }

    private func connect() {
        guard connected == nil else { return }
        var sheet: UIViewController = self
        while let parent = sheet.parent {
            sheet = parent
        }
        guard sheet.presentingViewController != nil, let presentation = sheet.presentationController else { return }
        relay.next = presentation.delegate
        presentation.delegate = relay
        connected = presentation
    }
}

private final class SheetCloseRelay: NSObject, UIAdaptivePresentationControllerDelegate {

    var hasUnsavedWork: () -> Bool = { false }
    var onAttempt: () -> Void = {}
    weak var next: UIAdaptivePresentationControllerDelegate?

    func presentationControllerShouldDismiss(_ presentationController: UIPresentationController) -> Bool {
        Wheels.settle()
        guard !hasUnsavedWork() else { return false }
        return next?.presentationControllerShouldDismiss?(presentationController) ?? true
    }

    func presentationControllerDidAttemptToDismiss(_ presentationController: UIPresentationController) {
        guard hasUnsavedWork() else {
            next?.presentationControllerDidAttemptToDismiss?(presentationController)
            return
        }
        onAttempt()
    }

    override func responds(to aSelector: Selector!) -> Bool {
        super.responds(to: aSelector) || next?.responds(to: aSelector) == true
    }

    override func forwardingTarget(for aSelector: Selector!) -> Any? {
        next
    }
}
