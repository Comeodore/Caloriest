import SwiftUI

extension Binding<RowSwipe> {

    func follow(_ translation: CGFloat) {
        wrappedValue.follow(translation)
    }

    func settle(_ translation: CGFloat, velocity _: CGFloat) {
        withAnimation(AppMotion.standard(duration: AppMotion.Duration.swipeSettle)) {
            wrappedValue.settle(at: translation)
        }
    }

    func tap(_ action: () -> Void) {
        guard wrappedValue.isOpen else {
            action()
            return
        }
        withAnimation(AppMotion.standard(duration: AppMotion.Duration.swipeSettle)) {
            wrappedValue.close()
        }
    }

    func closeAtOnce() {
        var transaction = Transaction()
        transaction.disablesAnimations = true
        withTransaction(transaction) {
            wrappedValue.close()
        }
    }
}

extension View {

    @ViewBuilder
    func swipeToDelete(_ swipe: Binding<RowSwipe>, isEnabled: Bool = true, onDelete: @escaping () -> Void) -> some View {
        if #available(iOS 27.0, *) {
            swipeActions {
                if isEnabled {
                    Button(role: .destructive, action: onDelete) {
                        Label("Delete", systemImage: "trash")
                    }
                }
            }
        } else {
            offset(x: swipe.wrappedValue.offset)
                .background(alignment: .trailing) {
                    if isEnabled {
                        SwipeDeleteButton(reveal: SwipeGeometry.reveal(forOffset: swipe.wrappedValue.offset)) {
                            swipe.closeAtOnce()
                            onDelete()
                        }
                    }
                }
                .clipped()
        }
    }

    @ViewBuilder
    func swipeToDeleteContainer() -> some View {
        if #available(iOS 27.0, *) {
            swipeActionsContainer()
        } else {
            self
        }
    }
}

private struct SwipeDeleteButton: View {

    let reveal: CGFloat
    let action: () -> Void

    var body: some View {
        Button(action: action) {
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
            .opacity(SwipeGeometry.actionContentOpacity(reveal: reveal))
            .frame(width: reveal, alignment: .trailing)
            .frame(maxHeight: .infinity)
            .background(.red)
            .clipped()
            .contentShape(Rectangle())
        }
        .buttonStyle(DeletePressBrightnessStyle())
    }
}
