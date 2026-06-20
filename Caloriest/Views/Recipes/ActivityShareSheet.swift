import OSLog
import SwiftUI
import UIKit

struct ActivityShareSheet: UIViewControllerRepresentable {

    private static let logger: Logger = .caloriest(.sharing)

    let item: URL
    let onComplete: @MainActor @Sendable (Bool) -> Void

    func makeUIViewController(context: Context) -> UIActivityViewController {
        let controller = UIActivityViewController(activityItems: [item], applicationActivities: nil)
        controller.completionWithItemsHandler = { activity, completed, _, error in
            if let error {
                Self.logger
                    .error("[Sharing] ActivityShareSheet.error msg=\(error.localizedDescription, privacy: .public)")
            }
            Self.logger
                .info(
                    "[Sharing] ActivityShareSheet.complete completed=\(completed, privacy: .public) activity=\(activity?.rawValue ?? "none", privacy: .public)"
                )
            onComplete(completed)
        }
        return controller
    }

    func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}
