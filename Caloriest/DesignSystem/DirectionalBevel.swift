import SwiftUI

enum DirectionalBevelSide {

    case highlight

    case shadow
}

struct DirectionalBevelHalfPath: Shape {

    let side: DirectionalBevelSide

    let explicitCornerRadius: CGFloat?

    let strokeInset: CGFloat

    func path(in rect: CGRect) -> Path {
        let geometry = BevelGeometry(rect: rect, strokeInset: strokeInset, cornerRadius: explicitCornerRadius)
        switch side {
        case .highlight: return geometry.highlightPath()
        case .shadow:    return geometry.shadowPath()
        }
    }

}

private struct BevelGeometry {

    let insetRect: CGRect

    let radius: CGFloat

    init(rect: CGRect, strokeInset: CGFloat, cornerRadius: CGFloat?) {
        let inset = rect.insetBy(dx: strokeInset, dy: strokeInset)
        let maxRadius = min(inset.width, inset.height) / 2
        self.insetRect = inset
        self.radius = min(cornerRadius ?? maxRadius, maxRadius)
    }

    var topRightCenter: CGPoint { CGPoint(x: insetRect.maxX - radius, y: insetRect.minY + radius) }

    var topLeftCenter: CGPoint { CGPoint(x: insetRect.minX + radius, y: insetRect.minY + radius) }

    var bottomLeftCenter: CGPoint { CGPoint(x: insetRect.minX + radius, y: insetRect.maxY - radius) }

    var bottomRightCenter: CGPoint { CGPoint(x: insetRect.maxX - radius, y: insetRect.maxY - radius) }

    var topRightDiagonalPoint: CGPoint {
        let offset = radius * cos(.pi / 4)
        return CGPoint(x: topRightCenter.x + offset, y: topRightCenter.y - offset)
    }

    func highlightPath() -> Path {
        var path = Path()
        path.move(to: topRightDiagonalPoint)
        path.addArc(
            center: topRightCenter,
            radius: radius,
            startAngle: .degrees(-45),
            endAngle: .degrees(-90),
            clockwise: true
        )
        path.addLine(to: CGPoint(x: insetRect.minX + radius, y: insetRect.minY))
        path.addArc(
            center: topLeftCenter,
            radius: radius,
            startAngle: .degrees(-90),
            endAngle: .degrees(-180),
            clockwise: true
        )
        path.addLine(to: CGPoint(x: insetRect.minX, y: insetRect.maxY - radius))
        path.addArc(
            center: bottomLeftCenter,
            radius: radius,
            startAngle: .degrees(180),
            endAngle: .degrees(135),
            clockwise: true
        )
        return path
    }

    func shadowPath() -> Path {
        var path = Path()
        path.move(to: topRightDiagonalPoint)
        path.addArc(
            center: topRightCenter,
            radius: radius,
            startAngle: .degrees(-45),
            endAngle: .degrees(0),
            clockwise: false
        )
        path.addLine(to: CGPoint(x: insetRect.maxX, y: insetRect.maxY - radius))
        path.addArc(
            center: bottomRightCenter,
            radius: radius,
            startAngle: .degrees(0),
            endAngle: .degrees(90),
            clockwise: false
        )
        path.addLine(to: CGPoint(x: insetRect.minX + radius, y: insetRect.maxY))
        path.addArc(
            center: bottomLeftCenter,
            radius: radius,
            startAngle: .degrees(90),
            endAngle: .degrees(135),
            clockwise: false
        )
        return path
    }
}

struct DirectionalBevel: ViewModifier {

    let cornerRadius: CGFloat?

    let highlight: Color

    let shadow: Color

    let lineWidth: CGFloat

    func body(content: Content) -> some View {
        content
            .overlay(
                DirectionalBevelHalfPath(
                    side: .highlight,
                    explicitCornerRadius: cornerRadius,
                    strokeInset: lineWidth / 2
                )
                .stroke(highlight, lineWidth: lineWidth)
            )
            .overlay(
                DirectionalBevelHalfPath(
                    side: .shadow,
                    explicitCornerRadius: cornerRadius,
                    strokeInset: lineWidth / 2
                )
                .stroke(shadow, lineWidth: lineWidth)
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
