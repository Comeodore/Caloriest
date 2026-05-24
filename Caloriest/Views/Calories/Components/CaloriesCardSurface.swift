import SwiftUI

struct CaloriesCardSurface<Content: View>: View {

    var radius: CGFloat = Radius.card
    var padding: CGFloat = 16
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            content()
        }
        .padding(padding)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(surface)
        .directionalBevel(
            cornerRadius: radius,
            highlight: AppColor.borderGlass,
            shadow: AppColor.borderGlassDark
        )
        .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
    }

    private var surface: some View {
        ZStack {
            RoundedRectangle(cornerRadius: radius, style: .continuous)
                .fill(.ultraThinMaterial)
            RoundedRectangle(cornerRadius: radius, style: .continuous)
                .fill(AppColor.bgElevated)
        }
    }
}
