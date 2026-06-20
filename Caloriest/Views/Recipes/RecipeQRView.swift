import OSLog
import SwiftUI

struct RecipeQRView: View {

    private static let logger: Logger = .caloriest(.sharing)

    let viewModel: RecipeShareViewModel

    var body: some View {
        VStack(spacing: 0) {
            if viewModel.phase == .failed || viewModel.phase == .offline {
                failureState
            } else {
                qrCard
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(OnbBackground().ignoresSafeArea())
        .accessibilityIdentifier("recipes.share.qr")
        .onAppear {
            Self.logger.info("[Sharing] QRView.appear recipes=\(viewModel.recipeCount, privacy: .public)")
        }
    }

    private var qrCard: some View {
        VStack(spacing: 18) {
            ZStack {
                RoundedRectangle(cornerRadius: Radius.card, style: .continuous)
                    .fill(Color.white)
                if let qrImage = viewModel.qrImage {
                    qrImage
                        .resizable()
                        .interpolation(.none)
                        .scaledToFit()
                        .frame(width: 240, height: 240)
                        .transition(.opacity)
                        .accessibilityIdentifier("recipes.share.qr.code")
                } else {
                    ProgressView()
                        .controlSize(.large)
                        .tint(AppColor.accentSystem)
                        .transition(.opacity)
                }
            }
            .frame(width: 280, height: 280)
            .animation(AppMotion.ease(duration: 0.28), value: qrReady)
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

    private var qrReady: Bool {
        viewModel.qrImage != nil
    }

    private var failureState: some View {
        ContentUnavailableView(
            "Couldn't create a code",
            systemImage: "qrcode",
            description: Text("Use Share link instead.")
        )
        .accessibilityIdentifier("recipes.share.qr.error")
    }
}
