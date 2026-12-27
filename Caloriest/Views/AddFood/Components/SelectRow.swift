import SwiftUI

struct SelectRow: View {

    let imageURL: String?
    let name: String
    let brand: String?
    let serving: String
    let kcal: Double?
    let picked: Bool
    let isEstimate: Bool
    let onToggle: () -> Void

    init(
        imageURL: String?,
        name: String,
        brand: String?,
        serving: String,
        kcal: Double?,
        picked: Bool,
        isEstimate: Bool = false,
        onToggle: @escaping () -> Void
    ) {
        self.imageURL = imageURL
        self.name = name
        self.brand = brand
        self.serving = serving
        self.kcal = kcal
        self.picked = picked
        self.isEstimate = isEstimate
        self.onToggle = onToggle
    }

    init(cartItem: CartItem, picked: Bool, onToggle: @escaping () -> Void) {
        self.init(
            imageURL: cartItem.imageURL,
            name: cartItem.displayName,
            brand: cartItem.brand,
            serving: Quantity.amount(100, isLiquid: cartItem.isLiquid),
            kcal: cartItem.per100g.kcal,
            picked: picked,
            isEstimate: cartItem.isEstimate,
            onToggle: onToggle
        )
    }

    var body: some View {
        Button(action: onToggle) {
            HStack(alignment: .center, spacing: 10) {
                PhotoChip(imageURL: imageURL)
                VStack(alignment: .leading, spacing: 1) {
                    Text(name)
                        .font(AppFont.rowTitle)
                        .kerning(-0.24)
                        .foregroundStyle(AppColor.textPrimary)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                        .truncationMode(.tail)
                    BrandedAmountLine(brand: brand, amount: amount)
                    if isEstimate {
                        GeminiEstimateLabel()
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                toggle
            }
            .photoRowHeight()
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .contentShape(Rectangle())
        }
        .buttonStyle(.rowHighlight)
        .shownWholeWhenPicked(picked)
    }

    private var toggle: some View {
        Image(systemName: picked ? "checkmark.circle.fill" : "plus.circle")
            .font(.system(size: 25, weight: .medium))
            .foregroundStyle(picked ? AppColor.accentCarbs : AppColor.textTertiary)
            .contentTransition(.symbolEffect(.replace.downUp.byLayer))
            .frame(width: 30, height: 30)
    }

    private var amount: String {
        guard let kcal else { return serving }
        return "\(serving) · \(Quantity.kcal(kcal))"
    }
}
