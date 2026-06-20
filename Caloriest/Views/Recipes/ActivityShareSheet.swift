import OSLog
import UIKit

@MainActor
enum ActivitySharePresenter {

    private static let logger: Logger = .caloriest(.sharing)

    static func present(url: URL, onComplete: @escaping @MainActor @Sendable (Bool) -> Void) {
        guard let presenter = topViewController() else {
            logger.error("[Sharing] ActivitySharePresenter.present missing presenting controller")
            return
        }
        let controller = UIActivityViewController(activityItems: [url], applicationActivities: nil)
        controller.completionWithItemsHandler = { activity, completed, _, error in
            if let error {
                logger.error("[Sharing] ActivitySharePresenter.error msg=\(error.localizedDescription, privacy: .public)")
            }
            logger
                .info(
                    "[Sharing] ActivitySharePresenter.complete completed=\(completed, privacy: .public) activity=\(activity?.rawValue ?? "none", privacy: .public)"
                )
            onComplete(completed)
        }
        if let popover = controller.popoverPresentationController {
            popover.sourceView = presenter.view
            popover.sourceRect = CGRect(
                x: presenter.view.bounds.midX,
                y: presenter.view.bounds.midY,
                width: 0,
                height: 0
            )
            popover.permittedArrowDirections = []
        }
        logger.info("[Sharing] ActivitySharePresenter.present")
        presenter.present(controller, animated: true)
    }

    private static func topViewController() -> UIViewController? {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        let active = scenes.first { $0.activationState == .foregroundActive } ?? scenes.first
        var top = active?.keyWindow?.rootViewController ?? active?.windows.first?.rootViewController
        while let presented = top?.presentedViewController {
            top = presented
        }
        return top
    }
}
