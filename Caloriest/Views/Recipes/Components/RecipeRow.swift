import CaloriestShared
import OSLog
import SwiftUI

struct RecipeRow: View {

    private static let logger: Logger = .caloriest(.recipe)

    let dish: Dish
    let onOpen: () -> Void
    let onDelete: () -> Void
    var onToggleSelect: () -> Void = {}
    var selectionMode: Bool = false
    var selected: Bool = false

    var body: some View {
        RecipeSwipeDeleteRow(
            deleteLabel: "Delete \(dish.name)",
            onDelete: onDelete,
            onTap: selectionMode ? handleToggle : handleOpen,
            swipeEnabled: !selectionMode
        ) {
            rowContent
        }
        .accessibilityAddTraits(selectionMode && selected ? [.isSelected] : [])
    }

    private var rowContent: some View {
        HStack(alignment: .center, spacing: 12) {
            RecipeEmojiChip(emoji: dish.emoji, size: 38)
            VStack(alignment: .leading, spacing: 2) {
                HStack(alignment: .center, spacing: 5) {
                    Text(dish.name)
                        .font(AppFont.rowTitle)
                        .kerning(-0.24)
                        .foregroundStyle(AppColor.textPrimary)
                        .lineLimit(1)
                        .truncationMode(.tail)
                    if dish.isLiquid == true {
                        Image(systemName: "drop.fill")
                            .font(.system(size: 12))
                            .foregroundStyle(AppColor.textTertiary)
                    }
                }
                Text(subline)
                    .font(AppFont.footnote.monospacedDigit())
                    .kerning(-0.08)
                    .foregroundStyle(AppColor.textSecondary)
                    .lineLimit(1)
                    .truncationMode(.tail)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            trailingAffordance
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
        .contentShape(Rectangle())
    }

    private var trailingAffordance: some View {
        Image(systemName: trailingSymbol)
            .font(.system(size: trailingSymbolSize, weight: .semibold))
            .foregroundStyle(trailingSymbolColor)
            .frame(width: 24, height: 24)
            .contentTransition(.symbolEffect(.replace))
            .animation(AppMotion.ease(duration: AppMotion.Duration.segmentedThumb), value: selectionMode)
            .animation(AppMotion.ease(duration: AppMotion.Duration.segmentedThumb), value: selected)
    }

    private var trailingSymbol: String {
        guard selectionMode else { return "chevron.right" }
        return selected ? "checkmark.circle.fill" : "plus.circle"
    }

    private var trailingSymbolColor: Color {
        selectionMode && selected ? AppColor.accentSystem : AppColor.textTertiary
    }

    private var trailingSymbolSize: CGFloat {
        selectionMode ? 22 : 13
    }

    private var subline: String {
        let unit = MacroFormat.unitShort(isLiquid: dish.isLiquid ?? false)
        if RecipeMath.isFixed(cookedWeightG: dish.cookedWeightG) {
            return "\(KcalFormat.plain(dish.totals.kcal)) kcal · whole portion"
        }
        return "\(KcalFormat.plain(dish.per100g.kcal)) kcal / 100 \(unit)"
    }

    private func handleOpen() {
        Self.logger.info("[Recipe] RecipeRow.tap open dishId=\(dish.id ?? "—", privacy: .private)")
        onOpen()
    }

    private func handleToggle() {
        Self.logger
            .info(
                "[Recipe] RecipeRow.toggleSelect dishId=\(dish.id ?? "—", privacy: .private) selected=\((!selected), privacy: .public)"
            )
        onToggleSelect()
    }
}
