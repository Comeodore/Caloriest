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
    var zoom: Namespace.ID?

    var body: some View {
        RecipeSwipeDeleteRow(
            onDelete: onDelete,
            onTap: selectionMode ? onToggleSelect : onOpen,
            swipeEnabled: !selectionMode,
            highlightsTap: !selectionMode
        ) {
            zoomSource(rowContent.background(AppColor.bgElevated), when: photo.url == nil)
                .contextMenuLiftShape()
                .contextMenu { menuItems }
        }
    }

    @ViewBuilder
    private var menuItems: some View {
        if !selectionMode {
            if !dish.isReceived {
                Button(action: onEdit) {
                    Label("Edit", systemImage: "pencil")
                }
            }
            Button(action: onShare) {
                Label("Share", systemImage: "square.and.arrow.up")
            }
        }
    }

    private var rowContent: some View {
        HStack(alignment: .center, spacing: 12) {
            zoomSource(photo, when: photo.url != nil)
            VStack(alignment: .leading, spacing: 2) {
                HStack(alignment: .center, spacing: 5) {
                    Text(dish.name)
                        .font(AppFont.headline)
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
        .photoRowHeight()
        .padding(.horizontal, 14)
        .padding(.vertical, 9)
        .contentShape(Rectangle())
    }

    private var photo: PhotoChip {
        PhotoChip(imageURL: dish.imageURL)
    }

    @ViewBuilder
    private func zoomSource(_ content: some View, when isSource: Bool) -> some View {
        if isSource, let zoom, let id = dish.id {
            content.zoomSource(id: id, in: zoom)
        } else {
            content
        }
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
}
