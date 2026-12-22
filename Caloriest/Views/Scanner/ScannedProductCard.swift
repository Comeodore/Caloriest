import SwiftUI

struct ScannedProductCard: View {

    let product: ScannedProduct
    let confirmTitle: LocalizedStringKey
    let onScanAgain: () -> Void
    let onConfirm: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            header
            HairlineSeparator(color: Color.white.opacity(0.12))
            MacroColumns(macros: product.per100g)
                .environment(\.colorScheme, .dark)
            actions
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: Radius.card, style: .continuous)
                .fill(Color.black.opacity(0.55))
        )
        .background(
            RoundedRectangle(cornerRadius: Radius.card, style: .continuous)
                .fill(.ultraThinMaterial)
        )
        .clipShape(RoundedRectangle(cornerRadius: Radius.card, style: .continuous))
    }

    private var header: some View {
        HStack(spacing: 12) {
            FoodEmojiChip(imageURL: product.imageURL, emoji: product.emoji, size: 56, radius: 14)
            VStack(alignment: .leading, spacing: 2) {
                eyebrow
                Text(product.name)
                    .font(AppFont.headline)
                    .kerning(-0.43)
                    .foregroundStyle(.white)
                    .lineLimit(2)
                if let details = product.details {
                    detail(details)
                }
                detail(product.per100Text)
                if let serving = product.servingText {
                    detail(serving)
                }
            }
            Spacer(minLength: 0)
        }
    }

    @ViewBuilder
    private var eyebrow: some View {
        if product.isEstimate {
            GeminiEstimateLabel(color: Color.white.opacity(0.7))
        } else {
            Text("Found")
                .font(AppFont.eyebrow)
                .kerning(0.5)
                .foregroundStyle(AppColor.accentCarbs)
                .textCase(.uppercase)
        }
    }

    private func detail(_ text: String) -> some View {
        Text(text)
            .font(AppFont.footnote.monospacedDigit())
            .foregroundStyle(Color.white.opacity(0.7))
    }

    private var actions: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 8) {
                scanAgainButton
                    .fixedSize(horizontal: true, vertical: false)
                confirmButton
            }
            VStack(spacing: 8) {
                confirmButton
                scanAgainButton
            }
        }
    }

    private var scanAgainButton: some View {
        Button(action: onScanAgain) {
            Text("Scan again")
                .font(AppFont.rowTitle)
                .foregroundStyle(.white)
                .padding(.horizontal, 18)
                .frame(maxWidth: .infinity, minHeight: 44)
                .background(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(Color.white.opacity(0.12))
                )
        }
        .buttonStyle(.plain)
    }

    private var confirmButton: some View {
        Button(action: onConfirm) {
            Text(confirmTitle)
                .font(AppFont.rowTitle)
                .foregroundStyle(AppColor.textOnAccent)
                .padding(.horizontal, 8)
                .frame(maxWidth: .infinity, minHeight: 44)
                .background(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(AppColor.accentCta)
                )
        }
        .buttonStyle(.plain)
    }
}
