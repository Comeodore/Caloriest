import SwiftUI

struct RecipeShareFailureView: View {

    let error: SharedRecipeError
    let onRetry: () -> Void

    var body: some View {
        ContentUnavailableView {
            Label("Couldn't share", systemImage: error == .request(.offline) ? "wifi.slash" : "exclamationmark.triangle")
        } description: {
            Text(message)
        } actions: {
            if case .request = error {
                Button("Try again", action: onRetry)
                    .buttonStyle(.borderedProminent)
                    .tint(AppColor.accentSystem)
            }
        }
    }

    private var message: String {
        switch error {
        case .request(.offline):
            String(localized: "Connect to the internet to create a link.")
        case let .request(failure):
            failure.message
        case .invalidPayload:
            String(localized: "A recipe has numbers that can't be right. Check its ingredients and cooked weight.")
        case .tooLarge:
            String(localized: "That's too much for one link. Choose fewer recipes.")
        case .notFound, .expired, .newerVersion:
            ProxyError.malformed.message
        }
    }
}
