import SwiftUI

struct DirectionalBevel: ViewModifier {

    let cornerRadius: CGFloat?
    let highlight: Color
    let shadow: Color
    let lineWidth: CGFloat

    func body(content: Content) -> some View {
        content.overlay(strokeOverlay)
    }

    @ViewBuilder
    private var strokeOverlay: some View {
        if let cornerRadius {
            stroke(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
        } else {
            stroke(Capsule())
        }
    }

    private func stroke(_ shape: some InsettableShape) -> some View {
        perimeterGradient
            .mask(shape.strokeBorder(lineWidth: lineWidth))
            .allowsHitTesting(false)
    }

    private var perimeterGradient: AngularGradient {
        AngularGradient(
            gradient: Gradient(stops: [
                .init(color: highlight, location: 0.0),
                .init(color: shadow, location: 0.5),
                .init(color: highlight, location: 1.0)
            ]),
            center: .center,
            startAngle: .degrees(-90),
            endAngle: .degrees(270)
        )
    }
}

extension View {

    func directionalBevel(
        cornerRadius: CGFloat? = nil,
        highlight: Color,
        shadow: Color,
        lineWidth: CGFloat = 1
    ) -> some View {
        modifier(
            DirectionalBevel(
                cornerRadius: cornerRadius,
                highlight: highlight,
                shadow: shadow,
                lineWidth: lineWidth
            )
        )
    }
}
