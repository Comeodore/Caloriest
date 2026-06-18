import OSLog
import SwiftUI

struct RecipeQRView: View {

    private static let logger: Logger = .caloriest(.sharing)

    let viewModel: RecipeShareViewModel

    var body: some View {
        VStack(spacing: 0) {
            if let qrImage = viewModel.qrImage {
                qrCard(qrImage)
            } else {
                failureState
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(OnbBackground().ignoresSafeArea())
        .accessibilityIdentifier("recipes.share.qr")
        .onAppear {
            Self.logger.info("[Sharing] QRView.appear recipes=\(viewModel.recipeCount, privacy: .public)")
        }
    }

    private func qrCard(_ image: Image) -> some View {
        VStack(spacing: 18) {
            image
                .resizable()
                .interpolation(.none)
                .scaledToFit()
                .frame(width: 240, height: 240)
                .padding(20)
                .background(
                    RoundedRectangle(cornerRadius: Radius.card, style: .continuous)
                        .fill(Color.white)
                )
                .accessibilityIdentifier("recipes.share.qr.code")
            VStack(spacing: 6) {
                Text(viewModel.recipeCount == 1 ? "1 recipe" : "\(viewModel.recipeCount) recipes")
                    .font(AppFont.headline)
                    .kerning(-0.43)
                    .foregroundStyle(AppColor.textPrimary)
                Text("Scan with Camera to import")
                    .font(AppFont.secondaryNote)
                    .kerning(-0.08)
                    .foregroundStyle(AppColor.textSecondary)
                    .multilineTextAlignment(.center)
            }
        }
        .padding(28)
    }

    private var failureState: some View {
        ContentUnavailableView(
            "Couldn't create a code",
            systemImage: "qrcode",
            description: Text("Try sharing fewer recipes, or send the file instead.")
        )
        .accessibilityIdentifier("recipes.share.qr.error")
    }
}
