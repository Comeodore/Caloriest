import SwiftUI

struct RecipeRow: View {

    let dish: Dish
    let onOpen: () -> Void
    let onDelete: () -> Void
    var onEdit: () -> Void = {}
    var onShare: () -> Void = {}
    var onToggleSelect: () -> Void = {}
    var selectionMode: Bool = false
    var selected: Bool = false

    var body: some View {
        RecipeSwipeDeleteRow(
            onDelete: onDelete,
            onTap: selectionMode ? handleToggle : handleOpen,
            swipeEnabled: !selectionMode
        ) {
            rowContent
                .background(AppColor.rowSolid)
                .contextMenuLiftShape()
                .contextMenu { menuItems }
        }
    }

    @ViewBuilder
    private var menuItems: some View {
        if !selectionMode {
            Button(action: onEdit) {
                Label("Edit", systemImage: "pencil")
            }
            Button(action: onShare) {
                Label("Share", systemImage: "square.and.arrow.up")
            }
        }
    }

    private var rowContent: some View {
        HStack(alignment: .center, spacing: 12) {
            FoodEmojiChip.recipe(imageURL: dish.imageURL, emoji: dish.emoji)
            VStack(alignment: .leading, spacing: 2) {
                HStack(alignment: .center, spacing: 5) {
                    Text(dish.name)
                        .font(AppFont.rowTitle)
                        .kerning(-0.24)
                        .foregroundStyle(AppColor.textPrimary)
                        .lineLimit(2)
                    if dish.isLiquid == true {
                        Image(systemName: "drop.fill")
                            .font(.system(size: 12))
                            .foregroundStyle(AppColor.textTertiary)
                    }
                }
                Text(dish.summaryLine)
                    .font(AppFont.footnote.monospacedDigit())
                    .kerning(-0.08)
                    .foregroundStyle(AppColor.textSecondary)
                    .lineLimit(2)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            trailingAffordance
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 9)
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

    private func handleOpen() {
        onOpen()
    }

    private func handleToggle() {
        onToggleSelect()
    }
}
