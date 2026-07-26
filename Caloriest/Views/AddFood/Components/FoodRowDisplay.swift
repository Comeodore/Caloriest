import SwiftUI

struct FoodRowDisplay: View {

    let name: String
    let brand: String?
    let kcalPer100g: Double?
    let servingText: String
    let imageURL: String?
    let emoji: String?
    let resolving: Bool
    let onTap: () -> Void

    @State private var showSpinner = false

    init(
        name: String,
        brand: String? = nil,
        kcalPer100g: Double? = nil,
        servingText: String = "100 g",
        imageURL: String? = nil,
        emoji: String? = nil,
        resolving: Bool = false,
        onTap: @escaping () -> Void
    ) {
        self.name = name
        self.brand = brand
        self.kcalPer100g = kcalPer100g
        self.servingText = servingText
        self.imageURL = imageURL
        self.emoji = emoji
        self.resolving = resolving
        self.onTap = onTap
    }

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
            VStack(alignment: .leading, spacing: 1) {
                Text(name)
                    .font(AppFont.rowTitle)
                    .kerning(-0.24)
                    .foregroundStyle(AppColor.textPrimary)
                    .lineLimit(1)
                    .truncationMode(.tail)
                Text(subtitle)
                    .font(AppFont.caption1.monospacedDigit())
                    .foregroundStyle(AppColor.textSecondary)
                    .lineLimit(1)
                    .truncationMode(.tail)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if showSpinner {
                ProgressView()
                    .controlSize(.small)
                    .tint(AppColor.textTertiary)
            } else if let kcalPer100g {
                KcalValueLabel(value: KcalFormat.plain(kcalPer100g))
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .contentShape(Rectangle())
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

    private var subtitle: String {
        servingText.withBrandPrefix(brand)
    }
}
