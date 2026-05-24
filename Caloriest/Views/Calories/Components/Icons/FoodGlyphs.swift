import SwiftUI

enum FoodGlyphName: String {
    case dropFill
    case flameFill
    case circleDashed
    case heartFill
    case sparkles
    case starFill
    case forkKnife
}

struct FoodGlyph: View {

    let name: FoodGlyphName
    let color: Color
    let size: CGFloat

    var body: some View {
        Group {
            switch name {
            case .dropFill: DropFillShape().fill(color)
            case .flameFill: FlameFillShape().fill(color)
            case .heartFill: HeartFillShape().fill(color)
            case .starFill: StarFillShape().fill(color)
            case .sparkles: SparklesFillShape().fill(color)
            case .circleDashed: CircleDashedShape()
                .stroke(
                    color,
                    style: StrokeStyle(
                        lineWidth: 1.8 * (size / 24.0),
                        lineCap: .round,
                        lineJoin: .round,
                        dash: [3.0 * (size / 24.0), 3.0 * (size / 24.0)]
                    )
                )
            case .forkKnife: ForkKnifeShape()
                .stroke(
                    color,
                    style: StrokeStyle(
                        lineWidth: 1.8 * (size / 24.0),
                        lineCap: .round,
                        lineJoin: .round
                    )
                )
            }
        }
        .frame(width: size, height: size)
    }
}

private struct PathBuilder {

    let sx: Double
    let sy: Double

    func point(_ x: Double, _ y: Double) -> CGPoint {
        CGPoint(x: x * sx, y: y * sy)
    }

    @discardableResult
    func relativeCubic(
        cursor: CGPoint,
        control1: (Double, Double),
        control2: (Double, Double),
        end: (Double, Double),
        path: inout Path
    ) -> CGPoint {
        let c1 = CGPoint(x: cursor.x + control1.0 * sx, y: cursor.y + control1.1 * sy)
        let c2 = CGPoint(x: cursor.x + control2.0 * sx, y: cursor.y + control2.1 * sy)
        let target = CGPoint(x: cursor.x + end.0 * sx, y: cursor.y + end.1 * sy)
        path.addCurve(to: target, control1: c1, control2: c2)
        return target
    }

    func svgArc(
        from: CGPoint,
        to: CGPoint,
        radii: (Double, Double),
        largeArc: Bool,
        sweep: Bool,
        path: inout Path
    ) {
        let rx = radii.0 * sx
        let ry = radii.1 * sy
        let dx = (from.x - to.x) / 2.0
        let dy = (from.y - to.y) / 2.0
        let rxsq = rx * rx
        let rysq = ry * ry
        var radicand = (rxsq * rysq - rxsq * dy * dy - rysq * dx * dx)
            / (rxsq * dy * dy + rysq * dx * dx)
        if radicand < 0 { radicand = 0 }
        let coef = (largeArc == sweep ? -1.0 : 1.0) * radicand.squareRoot()
        let cxPrime = coef * rx * dy / ry
        let cyPrime = -coef * ry * dx / rx
        let centerX = cxPrime + (from.x + to.x) / 2.0
        let centerY = cyPrime + (from.y + to.y) / 2.0
        let startAngle = atan2((dy - cyPrime) / ry, (dx - cxPrime) / rx)
        let endAngle = atan2((-dy - cyPrime) / ry, (-dx - cxPrime) / rx)
        path.addArc(
            center: CGPoint(x: centerX, y: centerY),
            radius: (rx + ry) / 2.0,
            startAngle: .radians(startAngle),
            endAngle: .radians(endAngle),
            clockwise: !sweep
        )
    }
}

private struct DropFillShape: Shape {

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let builder = PathBuilder(sx: rect.width / 24.0, sy: rect.height / 24.0)
        let start = builder.point(12, 2.69)
        let afterLine = builder.point(12 + 5.66, 2.69 + 5.66)
        let arcEnd = builder.point(12 + 5.66 - 11.31, 2.69 + 5.66)
        path.move(to: start)
        path.addLine(to: afterLine)
        builder.svgArc(
            from: afterLine,
            to: arcEnd,
            radii: (8, 8),
            largeArc: true,
            sweep: true,
            path: &path
        )
        path.closeSubpath()
        return path
    }
}

private struct FlameFillShape: Shape {

    private static let upperCubics: [FlameCubic] = [
        FlameCubic(control1: (0, -1.38), control2: (-0.5, -2), end: (-1, -3)),
        FlameCubic(control1: (-1.072, -2.143), control2: (-0.224, -4.054), end: (2, -6)),
        FlameCubic(control1: (0.5, 2.5), control2: (2, 4.9), end: (4, 6.5)),
        FlameCubic(control1: (2, 1.6), control2: (3, 3.5), end: (3, 5.5))
    ]

    private static let baseCubic = FlameCubic(
        control1: (0, -1.153),
        control2: (0.433, -2.294),
        end: (1, -3)
    )

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let builder = PathBuilder(sx: rect.width / 24.0, sy: rect.height / 24.0)
        var cursor = builder.point(8.5, 14.5)
        path.move(to: cursor)
        builder.svgArc(
            from: cursor,
            to: builder.point(11, 12),
            radii: (2.5, 2.5),
            largeArc: false,
            sweep: false,
            path: &path
        )
        cursor = builder.point(11, 12)
        for cubic in Self.upperCubics {
            cursor = builder.relativeCubic(
                cursor: cursor,
                control1: cubic.control1,
                control2: cubic.control2,
                end: cubic.end,
                path: &path
            )
        }
        let bigArcEnd = CGPoint(x: cursor.x - 14 * builder.sx, y: cursor.y)
        builder.svgArc(
            from: cursor,
            to: bigArcEnd,
            radii: (7, 7),
            largeArc: true,
            sweep: true,
            path: &path
        )
        cursor = builder.relativeCubic(
            cursor: bigArcEnd,
            control1: Self.baseCubic.control1,
            control2: Self.baseCubic.control2,
            end: Self.baseCubic.end,
            path: &path
        )
        builder.svgArc(
            from: cursor,
            to: builder.point(8.5, 14.5),
            radii: (2.5, 2.5),
            largeArc: false,
            sweep: false,
            path: &path
        )
        path.closeSubpath()
        return path
    }
}

private struct FlameCubic {
    let control1: (Double, Double)
    let control2: (Double, Double)
    let end: (Double, Double)
}

private struct HeartFillShape: Shape {

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let builder = PathBuilder(sx: rect.width / 24.0, sy: rect.height / 24.0)
        let start = builder.point(20.84, 4.61)
        path.move(to: start)
        builder.svgArc(
            from: start,
            to: builder.point(13.06, 4.61),
            radii: (5.5, 5.5),
            largeArc: false,
            sweep: false,
            path: &path
        )
        path.addLine(to: builder.point(12, 5.67))
        path.addLine(to: builder.point(10.94, 4.61))
        builder.svgArc(
            from: builder.point(10.94, 4.61),
            to: builder.point(3.16, 12.39),
            radii: (5.5, 5.5),
            largeArc: false,
            sweep: false,
            path: &path
        )
        path.addLine(to: builder.point(4.22, 13.45))
        path.addLine(to: builder.point(12, 21.23))
        path.addLine(to: builder.point(19.78, 13.45))
        path.addLine(to: builder.point(20.84, 12.39))
        builder.svgArc(
            from: builder.point(20.84, 12.39),
            to: start,
            radii: (5.5, 5.5),
            largeArc: false,
            sweep: false,
            path: &path
        )
        path.closeSubpath()
        return path
    }
}

private struct StarFillShape: Shape {

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let builder = PathBuilder(sx: rect.width / 24.0, sy: rect.height / 24.0)
        let points: [CGPoint] = [
            builder.point(12, 2),
            builder.point(15, 8.5),
            builder.point(22, 9.3),
            builder.point(17, 14.1),
            builder.point(18.2, 21),
            builder.point(12, 17.8),
            builder.point(5.8, 21),
            builder.point(7, 14.1),
            builder.point(2, 9.3),
            builder.point(9, 8.5)
        ]
        path.move(to: points[0])
        for point in points.dropFirst() {
            path.addLine(to: point)
        }
        path.closeSubpath()
        return path
    }
}

private struct SparklesFillShape: Shape {

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let builder = PathBuilder(sx: rect.width / 24.0, sy: rect.height / 24.0)
        let bigDiamond: [CGPoint] = [
            builder.point(12, 3),
            builder.point(13.6, 7.4),
            builder.point(18, 9),
            builder.point(13.6, 10.6),
            builder.point(12, 15),
            builder.point(10.4, 10.6),
            builder.point(6, 9),
            builder.point(10.4, 7.4)
        ]
        path.move(to: bigDiamond[0])
        for point in bigDiamond.dropFirst() {
            path.addLine(to: point)
        }
        path.closeSubpath()

        let smallDiamond: [CGPoint] = [
            builder.point(19, 14),
            builder.point(19.8, 16.2),
            builder.point(22, 17),
            builder.point(19.8, 17.8),
            builder.point(19, 20),
            builder.point(18.2, 17.8),
            builder.point(16, 17),
            builder.point(18.2, 16.2)
        ]
        path.move(to: smallDiamond[0])
        for point in smallDiamond.dropFirst() {
            path.addLine(to: point)
        }
        path.closeSubpath()
        return path
    }
}

private struct CircleDashedShape: Shape {

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let sx = rect.width / 24.0
        let sy = rect.height / 24.0
        path.addEllipse(
            in: CGRect(
                x: 3.0 * sx,
                y: 3.0 * sy,
                width: 18.0 * sx,
                height: 18.0 * sy
            )
        )
        return path
    }
}

private struct ForkKnifeShape: Shape {

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let builder = PathBuilder(sx: rect.width / 24.0, sy: rect.height / 24.0)
        path.move(to: builder.point(4, 2))
        path.addLine(to: builder.point(4, 9))
        path.addCurve(
            to: builder.point(6.5, 11.5),
            control1: builder.point(4, 10.5),
            control2: builder.point(5, 11.5)
        )
        path.addLine(to: builder.point(6.5, 22))

        path.move(to: builder.point(9, 2))
        path.addLine(to: builder.point(9, 9))

        path.move(to: builder.point(6.5, 2))
        path.addLine(to: builder.point(6.5, 9))

        path.move(to: builder.point(14, 14))
        path.addLine(to: builder.point(14, 2))
        path.addCurve(
            to: builder.point(18.5, 8),
            control1: builder.point(16.5, 2),
            control2: builder.point(18.5, 4.5)
        )
        path.addLine(to: builder.point(18.5, 12))
        path.addCurve(
            to: builder.point(16.5, 14),
            control1: builder.point(18.5, 13.1),
            control2: builder.point(17.6, 14)
        )
        path.addLine(to: builder.point(14, 14))
        path.closeSubpath()

        path.move(to: builder.point(16.5, 22))
        path.addLine(to: builder.point(16.5, 14))
        return path
    }
}
