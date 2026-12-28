import SwiftUI

extension Binding<RowSwipe> {

    func follow(_ travel: CGFloat) {
        wrappedValue.follow(travel)
    }

    func settle(_ travel: CGFloat, speed: CGFloat, onDelete: () -> Void) {
        let release = withAnimation(AppMotion.standard(duration: AppMotion.Duration.swipeSettle)) {
            wrappedValue.settle(at: travel, speed: speed)
        }
        if release == .delete { onDelete() }
    }

    func leave() {
        withAnimation(AppMotion.standard(duration: AppMotion.Duration.swipeSettle)) {
            wrappedValue.leave()
        }
    }

    func close() {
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

    func tap(_ action: () -> Void) {
        wrappedValue.isOpen ? close() : action()
    }
}

extension EnvironmentValues {

    @Entry var isRowDeleted: Bool = false
}

extension View {

    func swipeToDelete(
        _ swipe: Binding<RowSwipe>,
        isEnabled: Bool = true,
        onDelete: @escaping () -> Void
    ) -> some View {
        modifier(SwipeToDelete(swipe: swipe, isEnabled: isEnabled, onDelete: onDelete))
    }
}

private struct SwipeToDelete: ViewModifier {

    @Binding var swipe: RowSwipe
    let isEnabled: Bool
    let onDelete: () -> Void

    @Environment(\.isRowDeleted) private var isDeleted
    @Environment(\.isEnabled) private var takesTouches

    func body(content: Content) -> some View {
        content
            .offset(x: swipe.stretch)
            .animation(AppMotion.standard(duration: AppMotion.Duration.swipeStretch), value: swipe.crossings)
            .offset(x: swipe.follow)
            .background(alignment: .trailing) {
                if isEnabled {
                    SwipeDeleteButton(swipe: swipe) {
                        $swipe.leave()
                        onDelete()
                    }
                }
            }
            .clipped()
            .overlay {
                if isEnabled, takesTouches, !isDeleted {
                    PassthroughRowSwipeRecognizer(
                        onChanged: $swipe.follow,
                        onEnded: { $swipe.settle($0, speed: $1, onDelete: onDelete) }
                    )
                    .allowsHitTesting(false)
                }
            }
            .background {
                if swipe.isOpen {
                    TouchOutsideRecognizer { $swipe.close() }
                }
            }
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { swipe.width = $0 }
            .sensoryFeedback(.impact, trigger: swipe.crossings)
            .onChange(of: isDeleted) { _, isDeleted in
                if !isDeleted { $swipe.closeAtOnce() }
            }
            .onChange(of: isEnabled) { $swipe.close() }
            .onDisappear { $swipe.closeAtOnce() }
    }
}

private struct SwipeDeleteButton: View {

    private static let iconInset: CGFloat = 18

    let swipe: RowSwipe
    let action: () -> Void

    var body: some View {
        Interpolated(value: swipe.follow) { follow in
            Interpolated(value: swipe.stretch) { stretch in
                button(offset: follow + stretch)
            }
            .animation(AppMotion.standard(duration: AppMotion.Duration.swipeStretch), value: swipe.crossings)
        }
        .allowsHitTesting(swipe.isOpen)
    }

    private func button(offset: CGFloat) -> some View {
        Button(action: action) {
            VStack(spacing: 4) {
                Capsule(style: .continuous)
                    .fill(.red)
                    .overlay(alignment: swipe.isStretched ? .leading : .center) {
                        Image(systemName: "trash.fill")
                            .font(.system(size: 17))
                            .foregroundStyle(AppColor.textOnDestructive)
                            .padding(.leading, swipe.isStretched ? Self.iconInset : 0)
                    }
                Text("Delete")
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                    .opacity(swipe.isStretched ? 0 : 1)
            }
            .padding(.vertical, 4)
            .frame(width: SwipeGeometry.buttonWidth(forOffset: offset))
            .contentShape(Rectangle())
        }
        .buttonStyle(DeletePressBrightnessStyle())
        .scaleEffect(SwipeGeometry.buttonScale(forOffset: offset))
        .opacity(SwipeGeometry.buttonOpacity(forOffset: offset))
        .padding(.trailing, SwipeGeometry.buttonMargin)
    }
}

private struct Interpolated<Content: View>: View, Animatable {

    var value: CGFloat
    @ViewBuilder let content: (CGFloat) -> Content

    var animatableData: CGFloat {
        get { value }
        set { value = newValue }
    }

    var body: some View {
        content(value)
    }
}
