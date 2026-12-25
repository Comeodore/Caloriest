import SwiftUI

struct SelectRow: View {

    enum Thumb {
        case food(imageURL: String?, emoji: String?)
        case recipe(imageURL: String?, emoji: String?)

        init(_ item: CartItem) {
            self = switch item {
            case let .food(food):
                .food(imageURL: food.imageURL, emoji: food.emoji)
            case let .recipe(dish, _):
                .recipe(imageURL: dish.imageURL, emoji: dish.emoji)
            }
        }

        func chip(size: CGFloat = 48, radius: CGFloat = Radius.recipeEmojiChip) -> FoodEmojiChip {
            switch self {
            case let .food(imageURL, emoji):
                FoodEmojiChip(imageURL: imageURL, emoji: emoji, size: size, radius: radius)
            case let .recipe(imageURL, emoji):
                FoodEmojiChip.recipe(imageURL: imageURL, emoji: emoji, size: size, radius: radius)
            }
        }
    }

    let thumb: Thumb
    let name: String
    let brand: String?
    let serving: String
    let kcal: Double?
    let picked: Bool
    let isEstimate: Bool
    let onToggle: () -> Void

    init(
        thumb: Thumb,
        name: String,
        brand: String?,
        serving: String,
        kcal: Double?,
        picked: Bool,
        isEstimate: Bool = false,
        onToggle: @escaping () -> Void
    ) {
        self.thumb = thumb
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
            thumb: Thumb(cartItem),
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
                thumb.chip()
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
