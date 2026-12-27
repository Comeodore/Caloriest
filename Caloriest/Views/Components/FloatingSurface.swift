import SwiftUI

extension View {

    func floatingSurface(_ shape: some InsettableShape) -> some View {
        modifier(FloatingSurface(shape: shape))
    }
}

private struct FloatingSurface<Surface: InsettableShape>: ViewModifier {

    let shape: Surface

    func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            content
                .contentShape(shape)
                .glassEffect(.regular.interactive(), in: shape)
        } else {
            content
                .background {
                    shape
                        .fill(.ultraThinMaterial)
                        .overlay(shape.strokeBorder(AppColor.borderGlass, lineWidth: 1))
                        .shadow(color: Color.black.opacity(0.12), radius: 12, x: 0, y: 5)
                }
                .contentShape(shape)
        }
    }
}
