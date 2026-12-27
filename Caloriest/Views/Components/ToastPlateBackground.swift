import SwiftUI

private struct ToastPlateBackground: ViewModifier {

    private static let plateRadius: CGFloat = 18
    private static let outerHorizontalPadding: CGFloat = 16

    func body(content: Content) -> some View {
        content
            .padding(.leading, 12)
            .padding(.trailing, 8)
            .padding(.vertical, 10)
            .toastSurface(RoundedRectangle(cornerRadius: Self.plateRadius, style: .continuous))
            .padding(.horizontal, Self.outerHorizontalPadding)
    }
}

private struct ToastSurface<Surface: InsettableShape>: ViewModifier {

    let shape: Surface

    func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            content
                .background(AppColor.bgElevated, in: shape)
                .contentShape(shape)
                .glassEffect(.regular.interactive(), in: shape)
        } else {
            content
                .background {
                    shape
                        .fill(AppColor.bgElevated)
                        .directionalBevel(highlight: AppColor.borderGlass, shadow: AppColor.borderGlassDark)
                        .clipShape(shape)
                        .shadow(color: Color.black.opacity(0.16), radius: 16, x: 0, y: 12)
                }
                .contentShape(shape)
        }
    }
}

extension View {

    func toastSurface(_ shape: some InsettableShape) -> some View {
        modifier(ToastSurface(shape: shape))
    }

    func toastPlate() -> some View {
        modifier(ToastPlateBackground())
    }
}
