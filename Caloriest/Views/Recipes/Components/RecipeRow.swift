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
        if selectionMode {
            selectableRow
        } else {
            RecipeSwipeDeleteRow(
                deleteLabel: "Delete \(dish.name)",
                onDelete: onDelete,
                onTap: handleOpen
            ) {
                rowContent
            }
        }
    }

    private var selectableRow: some View {
        Button(action: handleToggle) {
            rowContent
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? [.isSelected] : [])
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
            trailingAffordance
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
        .contentShape(Rectangle())
    }

    @ViewBuilder
    private var trailingAffordance: some View {
        if selectionMode {
            selectToggle
                .transition(.opacity.combined(with: .scale(scale: 0.7)))
        } else {
            ChevronRightIcon(size: 14, color: AppColor.textTertiary)
        }
    }

    @ViewBuilder
    private var selectToggle: some View {
        if selected {
            CheckmarkCircleFillIcon(size: 24, color: AppColor.accentSystem)
        } else {
            PlusCircleIcon(size: 24, color: AppColor.textTertiary)
        }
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
