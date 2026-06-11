import CaloriestShared
import OSLog
import SwiftUI

struct RecipeRow: View {

    private static let logger: Logger = .caloriest(.recipe)

    let dish: Dish
    let onOpen: () -> Void
    let onDelete: () -> Void

    var body: some View {
        RecipeSwipeDeleteRow(
            deleteLabel: "Delete \(dish.name)",
            onDelete: onDelete,
            onTap: handleOpen
        ) {
            rowContent
        }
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
                        DropIcon(size: 12, color: AppColor.textTertiary)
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
            ChevronRightIcon(size: 14, color: AppColor.textTertiary)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
        .contentShape(Rectangle())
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
}
