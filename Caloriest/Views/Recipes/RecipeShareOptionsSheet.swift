import OSLog
import SwiftUI

struct RecipeShareOptionsSheet: View {

    private static let logger: Logger = .caloriest(.sharing)

    let viewModel: RecipeShareViewModel
    let onShared: () -> Void

    @State private var qrPresented: Bool = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            optionsCard
                .padding(.horizontal, 16)
                .padding(.top, 6)
            Spacer(minLength: 0)
        }
        .padding(.top, 22)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(SheetBackground().ignoresSafeArea())
        .presentationDetents([.height(248)])
        .presentationDragIndicator(.visible)
        .accessibilityIdentifier("recipes.share.options")
        .sheet(isPresented: $qrPresented) {
            RecipeQRView(viewModel: viewModel)
                .presentationDetents([.large])
                .presentationDragIndicator(.visible)
        }
        .onAppear {
            Self.logger.info("[Sharing] OptionsSheet.appear recipes=\(viewModel.recipeCount, privacy: .public)")
        }
    }

    private var header: some View {
        Text(viewModel.recipeCount == 1 ? "Share recipe" : "Share \(viewModel.recipeCount) recipes")
            .font(AppFont.headline)
            .kerning(-0.43)
            .foregroundStyle(AppColor.textPrimary)
            .padding(.horizontal, 20)
            .padding(.bottom, 12)
    }

    private var optionsCard: some View {
        GlassSurface(radius: Radius.recipeListCard, padding: 0) {
            VStack(spacing: 0) {
                qrRow
                HairlineSeparator()
                    .padding(.leading, 56)
                fileRow
            }
        }
    }

    private var qrRow: some View {
        Button(action: handleQRTap) {
            optionRow(
                icon: AnyView(QRGlyph(size: 22, color: AppColor.accentSystem)),
                title: "QR code",
                subtitle: "Scan with Camera to import"
            )
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("recipes.share.options.qr")
    }

    @ViewBuilder
    private var fileRow: some View {
        if let fileURL = viewModel.fileURL {
            ShareLink(item: fileURL) {
                optionRow(
                    icon: AnyView(ShareIcon(size: 21, color: AppColor.accentSystem)),
                    title: "AirDrop or share file",
                    subtitle: "Send a .caloriestrecipe file"
                )
            }
            .buttonStyle(.plain)
            .simultaneousGesture(TapGesture().onEnded { handleFileTap() })
            .accessibilityIdentifier("recipes.share.options.file")
        } else {
            optionRow(
                icon: AnyView(ShareIcon(size: 21, color: AppColor.textTertiary)),
                title: "AirDrop or share file",
                subtitle: "Couldn't prepare the file"
            )
            .opacity(0.5)
        }
    }

    private func optionRow(icon: AnyView, title: String, subtitle: String) -> some View {
        HStack(alignment: .center, spacing: 14) {
            ZStack {
                RoundedRectangle(cornerRadius: Radius.recipeIconBadge, style: .continuous)
                    .fill(AppColor.bgTint)
                    .frame(width: 38, height: 38)
                icon
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(AppFont.rowTitle)
                    .kerning(-0.24)
                    .foregroundStyle(AppColor.textPrimary)
                Text(subtitle)
                    .font(AppFont.footnote)
                    .kerning(-0.08)
                    .foregroundStyle(AppColor.textSecondary)
            }
            Spacer(minLength: 0)
            ChevronRightIcon(size: 14, color: AppColor.textTertiary)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 13)
        .contentShape(Rectangle())
    }

    private func handleQRTap() {
        Self.logger.info("[Sharing] OptionsSheet.qr tap recipes=\(viewModel.recipeCount, privacy: .public)")
        qrPresented = true
    }

    private func handleFileTap() {
        Self.logger.info("[Sharing] OptionsSheet.file shared recipes=\(viewModel.recipeCount, privacy: .public)")
        onShared()
    }
}

private struct QRGlyph: View {

    let size: CGFloat
    let color: Color

    var body: some View {
        // swiftlint:disable:next sf_symbol_needs_source_trace
        Image(systemName: "qrcode")
            .font(.system(size: size, weight: .regular))
            .foregroundStyle(color)
    }
}
