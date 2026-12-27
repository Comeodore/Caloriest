import SwiftUI

struct GlassSurfaceStyle {

    var fill: Color
    var border: Color = AppColor.borderCard

    static let app = GlassSurfaceStyle(fill: AppColor.bgElevated)

    static let onb = GlassSurfaceStyle(fill: AppColor.Onb.elevated)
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
            .background(shape.fill(style.fill))
            .overlay(shape.strokeBorder(style.border, lineWidth: 1).allowsHitTesting(false))
            .clipShape(shape)
    }

    private var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: radius, style: .continuous)
    }
}

private struct GlassSurfaceRow: ViewModifier {

    let index: Int
    let count: Int
    let radius: CGFloat
    let style: GlassSurfaceStyle

    func body(content: Content) -> some View {
        content
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(style.fill)
            .overlay(border)
            .clipShape(shape)
    }

    private var isFirst: Bool {
        index == 0
    }

    private var isLast: Bool {
        index == count - 1
    }

    private var shape: UnevenRoundedRectangle {
        UnevenRoundedRectangle(
            topLeadingRadius: isFirst ? radius : 0,
            bottomLeadingRadius: isLast ? radius : 0,
            bottomTrailingRadius: isLast ? radius : 0,
            topTrailingRadius: isFirst ? radius : 0,
            style: .continuous
        )
    }

    private var border: some View {
        shape.strokeBorder(style.border, lineWidth: 1)
            .padding(.top, isFirst ? 0 : -1)
            .padding(.bottom, isLast ? 0 : -1)
            .allowsHitTesting(false)
    }
}

extension View {

    func glassSurfaceRow(
        _ index: Int,
        of count: Int,
        radius: CGFloat = Radius.card,
        style: GlassSurfaceStyle = .app
    ) -> some View {
        modifier(GlassSurfaceRow(index: index, count: count, radius: radius, style: style))
    }

    func glassSurfaceBackground(
        radius: CGFloat = Radius.card,
        style: GlassSurfaceStyle = .app
    ) -> some View {
        modifier(GlassSurfaceBackground(radius: radius, style: style))
    }
}
