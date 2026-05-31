import SwiftUI

struct GlassSurfaceStyle {

    var fill: Color
    var highlightBorder: Color
    var shadowBorder: Color

    static let app = GlassSurfaceStyle(
        fill: AppColor.bgElevated,
        highlightBorder: AppColor.borderGlass,
        shadowBorder: AppColor.borderGlassDark
    )

    static let onb = GlassSurfaceStyle(
        fill: AppColor.Onb.elevated,
        highlightBorder: AppColor.Onb.border,
        shadowBorder: AppColor.Onb.borderDark
    )
}

struct GlassSurface<Content: View>: View {

    var radius: CGFloat = Radius.card
    var padding: CGFloat = 0
    var alignment: Alignment = .leading
    var style: GlassSurfaceStyle = .app
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(alignment: horizontalAlignment, spacing: 0) {
            content()
        }
        .padding(padding)
        .frame(maxWidth: .infinity, alignment: alignment)
        .glassSurfaceBackground(radius: radius, style: style)
    }

    private var horizontalAlignment: HorizontalAlignment {
        switch alignment {
        case .leading, .topLeading, .bottomLeading: .leading
        case .trailing, .topTrailing, .bottomTrailing: .trailing
        default: .center
        }
    }
}

private struct GlassSurfaceBackground: ViewModifier {

    let radius: CGFloat
    let style: GlassSurfaceStyle

    func body(content: Content) -> some View {
        content
            .background(surface)
            .directionalBevel(
                cornerRadius: radius,
                highlight: style.highlightBorder,
                shadow: style.shadowBorder
            )
            .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
    }

    private var surface: some View {
        ZStack {
            RoundedRectangle(cornerRadius: radius, style: .continuous)
                .fill(.ultraThinMaterial)
            RoundedRectangle(cornerRadius: radius, style: .continuous)
                .fill(style.fill)
        }
    }
}

extension View {

    func glassSurfaceBackground(
        radius: CGFloat = Radius.card,
        style: GlassSurfaceStyle = .app
    ) -> some View {
        modifier(GlassSurfaceBackground(radius: radius, style: style))
    }
}
