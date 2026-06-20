import SwiftUI

struct SelectRow: View {

    enum Thumb {
        case food(emoji: String?, foodId: String?, name: String)
        case recipe(emoji: String?)
    }

    let thumb: Thumb
    let name: String
    let brand: String?
    let serving: String
    let kcal: Double?
    let picked: Bool
    let onToggle: () -> Void

    init(
        thumb: Thumb,
        name: String,
        brand: String?,
        serving: String,
        kcal: Double?,
        picked: Bool,
        onToggle: @escaping () -> Void
    ) {
        self.thumb = thumb
        self.name = name
        self.brand = brand
        self.serving = serving
        self.kcal = kcal
        self.picked = picked
        self.onToggle = onToggle
    }

    init(cartItem: CartItem, picked: Bool, onToggle: @escaping () -> Void) {
        let thumb: Thumb = switch cartItem {
        case let .food(food):
            .food(emoji: food.emoji, foodId: nil, name: food.name)
        case let .recipe(dish, _):
            .recipe(emoji: dish.emoji)
        }
        self.init(
            thumb: thumb,
            name: cartItem.displayName,
            brand: cartItem.brand,
            serving: "100 \(MacroFormat.unitShort(isLiquid: cartItem.isLiquid))",
            kcal: cartItem.per100g.kcal,
            picked: picked,
            onToggle: onToggle
        )
    }

    var body: some View {
        Button(action: onToggle) {
            HStack(alignment: .center, spacing: 10) {
                thumbView
                VStack(alignment: .leading, spacing: 1) {
                    Text(name)
                        .font(AppFont.rowTitle)
                        .kerning(-0.24)
                        .foregroundStyle(AppColor.textPrimary)
                        .lineLimit(1)
                        .truncationMode(.tail)
                    Text(subtitle)
                        .font(AppFont.caption1.monospacedDigit())
                        .foregroundStyle(AppColor.accentCarbs)
                        .lineLimit(1)
                        .truncationMode(.tail)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                toggle
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(picked ? [.isSelected] : [])
    }

    @ViewBuilder
    private var thumbView: some View {
        switch thumb {
        case let .food(emoji, foodId, thumbName):
            FoodEmojiChip(emoji: emoji, foodId: foodId, name: thumbName, size: 36, radius: 9)
        case let .recipe(emoji):
            RecipeEmojiChip(emoji: emoji, size: 36, radius: 9)
        }
    }

    private var toggle: some View {
        Group {
            if picked {
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 25))
                    .foregroundStyle(AppColor.accentCarbs)
            } else {
                Image(systemName: "plus.circle")
                    .font(.system(size: 25, weight: .medium))
                    .foregroundStyle(AppColor.textTertiary)
            }
        }
        .accessibilityHidden(true)
    }

    private var subtitle: String {
        let trimmedBrand = brand?.trimmingCharacters(in: .whitespacesAndNewlines)
        var head = serving
        if let trimmedBrand, !trimmedBrand.isEmpty {
            head = "\(trimmedBrand) · \(serving)"
        }
        guard let kcal else { return head }
        return "\(head) · \(KcalFormat.plain(kcal)) kcal"
    }
}
