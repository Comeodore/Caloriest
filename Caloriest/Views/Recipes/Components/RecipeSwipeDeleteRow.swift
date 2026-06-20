import OSLog
import SwiftUI

struct RecipeSwipeDeleteRow<Content: View>: View {

    private static var logger: Logger {
        .caloriest(.recipe)
    }

    let deleteLabel: String
    let onDelete: () -> Void
    var onTap: (() -> Void)?
    var swipeEnabled: Bool = true
    @ViewBuilder let content: () -> Content

    @State private var dragTranslation: CGFloat = 0
    @State private var isRevealed: Bool = false

    var body: some View {
        ZStack(alignment: .trailing) {
            if swipeEnabled {
                deleteAction
            }
            content()
                .background(AppColor.rowSolid)
                .overlay {
                    if swipeEnabled {
                        PassthroughRowSwipeRecognizer(
                            onChanged: handleSwipeChanged,
                            onEnded: handleSwipeEnded
                        )
                        .allowsHitTesting(false)
                    }
                }
                .simultaneousGesture(
                    TapGesture().onEnded {
                        handleRowTap()
                    }
                )
                .offset(x: visibleOffset)
        }
        .clipped()
    }

    private var deleteAction: some View {
        Button {
            handleDelete()
        } label: {
            VStack(spacing: 2) {
                Image(systemName: "trash")
                    .font(.system(size: 20, weight: .medium))
                    .foregroundStyle(AppColor.textOnAccent)
                Text("Delete")
                    .font(AppFont.inlineBadge)
                    .kerning(-0.08)
                    .foregroundStyle(AppColor.textOnAccent)
            }
            .frame(width: SwipeGeometry.reveal)
            .opacity(SwipeGeometry.actionContentOpacity(reveal: revealWidth))
            .frame(width: revealWidth, alignment: .trailing)
            .frame(maxHeight: .infinity)
            .background(AppColor.destructive)
            .clipped()
            .contentShape(Rectangle())
        }
        .buttonStyle(DeletePressBrightnessStyle())
        .accessibilityLabel(deleteLabel)
    }

    private var visibleOffset: CGFloat {
        let base: CGFloat = isRevealed ? -SwipeGeometry.reveal : 0
        return SwipeGeometry.visibleOffset(base: base, drag: dragTranslation)
    }

    private var revealWidth: CGFloat {
        SwipeGeometry.reveal(forOffset: visibleOffset)
    }

    private func handleRowTap() {
        if isRevealed {
            Self.logger.info("[Recipe] SwipeRow.tap closing swipe")
            snapBack()
            return
        }
        onTap?()
    }

    private func handleSwipeChanged(_ translationX: CGFloat) {
        dragTranslation = translationX
    }

    private func handleSwipeEnded(translationX: CGFloat, velocityX: CGFloat) {
        let base: CGFloat = isRevealed ? -SwipeGeometry.reveal : 0
        let settledOffset = SwipeGeometry.visibleOffset(base: base, drag: translationX)
        if SwipeGeometry.settlesOpen(drag: settledOffset) {
            snapToRevealed()
        } else {
            snapBack()
        }
    }

    private func snapBack() {
        Self.logger.info("[Recipe] SwipeRow.settle closed")
        withAnimation(AppMotion.standard(duration: AppMotion.Duration.swipeSettle)) {
            dragTranslation = 0
            isRevealed = false
        }
    }

    private func snapToRevealed() {
        Self.logger.info("[Recipe] SwipeRow.settle open")
        withAnimation(AppMotion.standard(duration: AppMotion.Duration.swipeSettle)) {
            dragTranslation = 0
            isRevealed = true
        }
    }

    private func handleDelete() {
        Self.logger.info("[Recipe] SwipeRow.delete tap")
        var resetTransaction = Transaction()
        resetTransaction.disablesAnimations = true
        withTransaction(resetTransaction) {
            isRevealed = false
            dragTranslation = 0
        }
        onDelete()
    }
}
