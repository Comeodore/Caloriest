import SwiftUI

private struct ToastPlateBackground: ViewModifier {

    private static let plateRadius: CGFloat = 18
    private static let outerHorizontalPadding: CGFloat = 12

    func body(content: Content) -> some View {
        content
            .padding(.leading, 12)
            .padding(.trailing, 8)
            .padding(.vertical, 10)
            .background(plateBackground)
            .padding(.horizontal, Self.outerHorizontalPadding)
            .shadow(color: Color.black.opacity(0.16), radius: 16, x: 0, y: 12)
    }

    @ViewBuilder
    private var plateBackground: some View {
        let shape = RoundedRectangle(cornerRadius: Self.plateRadius, style: .continuous)
        if #available(iOS 26.0, *) {
            shape
                .fill(.clear)
                .glassEffect(.regular.interactive(), in: shape)
        } else {
            shape
                .fill(.ultraThinMaterial)
                .overlay(shape.fill(AppColor.bgElevated))
                .directionalBevel(
                    highlight: AppColor.borderGlass,
                    shadow: AppColor.borderGlassDark
                )
                .clipShape(shape)
        }
    }
}

extension View {

    func toastPlate() -> some View {
        modifier(ToastPlateBackground())
    }
}
