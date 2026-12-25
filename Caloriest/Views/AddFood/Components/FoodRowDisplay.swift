import SwiftUI

struct FoodRowDisplay: View {

    let name: String
    let details: String?
    let kcalPer100g: Double?
    let isLiquid: Bool
    let imageURL: String?
    var emoji: String?
    var isOwnProduct = false
    var resolving = false
    let onTap: () -> Void

    @State private var showSpinner = false

    var body: some View {
        Button(action: onTap) {
            rowContent
        }
        .buttonStyle(RowHighlightPressStyle(held: resolving))
        .task(id: resolving) { await updateSpinner() }
    }

    private var rowContent: some View {
        HStack(alignment: .center, spacing: 10) {
            FoodEmojiChip(imageURL: imageURL, emoji: emoji)
            VStack(alignment: .leading, spacing: 2) {
                Text(name)
                    .font(AppFont.rowTitle)
                    .kerning(-0.24)
                    .foregroundStyle(AppColor.textPrimary)
                    .lineLimit(2)
                if let details {
                    caption(Text(details))
                        .lineLimit(2)
                }
                if isOwnProduct {
                    caption(Text("\(Image(systemName: "checkmark.circle.fill")) In your products"))
                }
            }
            .multilineTextAlignment(.leading)
            .frame(maxWidth: .infinity, alignment: .leading)
            trailing
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .contentShape(Rectangle())
    }

    @ViewBuilder
    private var trailing: some View {
        if showSpinner {
            ProgressView()
                .controlSize(.small)
                .tint(AppColor.textTertiary)
        } else if let kcalPer100g {
            VStack(alignment: .trailing, spacing: 2) {
                KcalValueLabel(value: KcalFormat.plain(kcalPer100g))
                caption(isLiquid ? Text("per 100\u{00A0}ml") : Text("per 100\u{00A0}g"))
            }
            .fixedSize()
        }
    }

    private func caption(_ text: Text) -> some View {
        text
            .font(AppFont.caption1.monospacedDigit())
            .foregroundStyle(AppColor.textSecondary)
    }

    private func updateSpinner() async {
        guard resolving else {
            showSpinner = false
            return
        }
        do {
            try await Task.sleep(for: .seconds(AppMotion.Duration.searchDebounce))
            showSpinner = true
        } catch {
            showSpinner = false
        }
    }
}
