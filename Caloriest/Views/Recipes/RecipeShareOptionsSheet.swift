import OSLog
import SwiftUI

struct RecipeShareOptionsSheet: View {

    private static let logger: Logger = .caloriest(.sharing)

    private let shareValidityDays = 30

    let viewModel: RecipeShareViewModel
    let uid: String
    let onShared: () -> Void

    @State private var qrPresented: Bool = false
    @State private var shareLinkPresented: Bool = false
    @State private var appearInstant: ContinuousClock.Instant?

    var body: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 0)
            content
                .padding(.horizontal, 16)
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(SheetBackground().ignoresSafeArea())
        .presentationDetents([.height(296)])
        .presentationDragIndicator(.visible)
        .accessibilityIdentifier("recipes.share.options")
        .sheet(isPresented: $qrPresented, onDismiss: handleQRDismiss) {
            RecipeQRView(viewModel: viewModel)
                .presentationDetents([.large])
                .presentationDragIndicator(.visible)
        }
        .sheet(isPresented: $shareLinkPresented) {
            if let shareURL = viewModel.shareURL {
                ActivityShareSheet(item: shareURL, onComplete: handleShareLinkComplete)
            }
        }
        .task {
            let gapMs = appearInstant.map { shareTimingMs(ContinuousClock().now - $0) }
            Self.logger
                .info(
                    "[Sharing] OptionsSheet.publish-start gap-from-appear=\(gapMs ?? -1, privacy: .public)ms"
                )
            await viewModel.publish(uid: uid)
        }
        .onAppear {
            appearInstant = ContinuousClock().now
            Self.logger.info("[Sharing] OptionsSheet.appear recipes=\(viewModel.recipeCount, privacy: .public)")
        }
    }

    @ViewBuilder
    private var content: some View {
        switch viewModel.phase {
        case .publishing, .ready:
            readyState
        case .offline:
            offlineState
        case .failed:
            failedState
        }
    }

    private var readyState: some View {
        VStack(spacing: 16) {
            header
            optionsCard
            validityNote
        }
    }

    private var header: some View {
        Text(viewModel.recipeCount == 1 ? "Share recipe" : "Share \(viewModel.recipeCount) recipes")
            .font(AppFont.headline)
            .kerning(-0.43)
            .foregroundStyle(AppColor.textPrimary)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
    }

    private var validityNote: some View {
        Text("This link and QR code stay active for \(shareValidityDays) days.")
            .font(AppFont.caption1)
            .kerning(-0.08)
            .foregroundStyle(AppColor.textTertiary)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
            .accessibilityIdentifier("recipes.share.options.validity")
    }

    private var offlineState: some View {
        ContentUnavailableView(
            "You're offline",
            systemImage: "wifi.slash",
            description: Text("Connect to the internet to create a share link.")
        )
        .accessibilityIdentifier("recipes.share.options.offline")
    }

    private var failedState: some View {
        ContentUnavailableView(
            "Couldn't share",
            systemImage: "exclamationmark.triangle",
            description: Text("Something went wrong. Close and try again.")
        )
        .accessibilityIdentifier("recipes.share.options.failed")
    }

    private var optionsCard: some View {
        GlassSurface(radius: Radius.recipeListCard, padding: 0) {
            VStack(spacing: 0) {
                qrRow
                HairlineSeparator()
                    .padding(.leading, 56)
                shareLinkRow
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
    private var shareLinkRow: some View {
        if viewModel.shareURL != nil {
            Button(action: handleShareLinkTap) {
                shareLinkLabel
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("recipes.share.options.link")
        } else {
            shareLinkLabel
                .accessibilityIdentifier("recipes.share.options.link")
        }
    }

    private var shareLinkLabel: some View {
        optionRow(
            icon: AnyView(
                Image(systemName: "square.and.arrow.up")
                    .font(.system(size: 21, weight: .medium))
                    .foregroundStyle(AppColor.accentSystem)
            ),
            title: "Share link",
            subtitle: "Send a link to import"
        )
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
            Image(systemName: "chevron.right")
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(AppColor.textTertiary)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 13)
        .contentShape(Rectangle())
    }

    private func handleQRTap() {
        Self.logger.info("[Sharing] OptionsSheet.qr tap recipes=\(viewModel.recipeCount, privacy: .public)")
        qrPresented = true
    }

    private func handleShareLinkTap() {
        Self.logger.info("[Sharing] OptionsSheet.link present recipes=\(viewModel.recipeCount, privacy: .public)")
        shareLinkPresented = true
    }

    private func handleShareLinkComplete(_ completed: Bool) {
        Self.logger.info("[Sharing] OptionsSheet.link completed=\(completed, privacy: .public)")
        guard completed else { return }
        onShared()
    }

    private func handleQRDismiss() {
        let succeeded = viewModel.phase == .ready
        Self.logger.info("[Sharing] OptionsSheet.qr dismiss publishReady=\(succeeded, privacy: .public)")
        guard succeeded else { return }
        onShared()
    }
}

private struct QRGlyph: View {

    let size: CGFloat
    let color: Color

    var body: some View {
        Image(systemName: "qrcode")
            .font(.system(size: size, weight: .regular))
            .foregroundStyle(color)
    }
}
