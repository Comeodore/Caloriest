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
            if error.canBeTriedAgain {
                Button("Try again", action: onRetry)
                    .buttonStyle(.borderedProminent)
                    .tint(AppColor.accentSystem)
            }
        }
    }

    private var message: String {
        error == .notFound ? ProxyError.malformed.message : error.message
    }
}
