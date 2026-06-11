import SwiftUI

struct ChefPotIcon: View {

    let size: CGFloat
    let color: Color

    init(size: CGFloat = 18, color: Color) {
        self.size = size
        self.color = color
    }

    var body: some View {
        StrokeIcon(ChefPotShape(), size: size, color: color)
    }
}

struct ChefPotShape: Shape {

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let g = ViewBox24(rect)

        path.move(to: g.point(4, 10))
        path.addLine(to: g.point(20, 10))
        path.addLine(to: g.point(20, 16))
        path.addArc(tangent1End: g.point(20, 20), tangent2End: g.point(16, 20), radius: 4 * g.sx)
        path.addLine(to: g.point(8, 20))
        path.addArc(tangent1End: g.point(4, 20), tangent2End: g.point(4, 16), radius: 4 * g.sx)
        path.addLine(to: g.point(4, 10))
        path.closeSubpath()

        path.move(to: g.point(2, 10))
        path.addLine(to: g.point(22, 10))

        path.move(to: g.point(9, 6.5))
        path.addCurve(to: g.point(10.5, 4.5), control1: g.point(9, 5.5), control2: g.point(9.8, 5))

        path.move(to: g.point(14, 6.5))
        path.addCurve(to: g.point(15.5, 4.5), control1: g.point(14, 5.5), control2: g.point(14.8, 5))

        return path
    }
}

struct DropIcon: View {

    let size: CGFloat
    let color: Color

    init(size: CGFloat = 17, color: Color) {
        self.size = size
        self.color = color
    }

    var body: some View {
        StrokeIcon(DropShape(), size: size, color: color)
    }
}

struct DropShape: Shape {

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let g = ViewBox24(rect)
        let tip = g.point(12, 3.2)
        let rightShoulder = g.point(16.95, 8.15)
        let center = g.point(12, 13.1)
        let radius = 7 * g.sx

        path.move(to: tip)
        path.addLine(to: rightShoulder)
        path.addArc(
            center: center,
            radius: radius,
            startAngle: .degrees(-45),
            endAngle: .degrees(225),
            clockwise: false
        )
        path.closeSubpath()
        return path
    }
}

struct ThermometerIcon: View {

    let size: CGFloat
    let color: Color

    init(size: CGFloat = 22, color: Color) {
        self.size = size
        self.color = color
    }

    var body: some View {
        StrokeIcon(ThermometerShape(), size: size, color: color)
    }
}

struct ThermometerShape: Shape {

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let g = ViewBox24(rect)
        let stemRadius = 2.5 * g.sx
        let bulbRadius = 4.5 * g.sx
        let bulbDropY = 14.0.squareRoot()
        let bulbCenter = g.point(11.5, 14.76 + bulbDropY)
        let shoulderAngle = Angle(radians: atan2(bulbDropY, 2.5))

        path.move(to: g.point(14, 14.76))
        path.addLine(to: g.point(14, 3.5))
        path.addArc(
            center: g.point(11.5, 3.5),
            radius: stemRadius,
            startAngle: .degrees(0),
            endAngle: .degrees(180),
            clockwise: true
        )
        path.addLine(to: g.point(9, 14.76))
        path.addArc(
            center: bulbCenter,
            radius: bulbRadius,
            startAngle: .degrees(-180) + shoulderAngle,
            endAngle: -shoulderAngle,
            clockwise: true
        )
        path.closeSubpath()
        return path
    }
}

struct GlobeIcon: View {

    let size: CGFloat
    let color: Color

    init(size: CGFloat = 13, color: Color) {
        self.size = size
        self.color = color
    }

    var body: some View {
        StrokeIcon(GlobeShape(), size: size, color: color)
    }
}

struct GlobeShape: Shape {

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let g = ViewBox24(rect)
        path.addEllipse(in: g.rect(x: 3, y: 3, width: 18, height: 18))
        path.move(to: g.point(3, 12))
        path.addLine(to: g.point(21, 12))
        path.move(to: g.point(12, 3))
        path.addCurve(to: g.point(12, 21), control1: g.point(14.5, 5.5), control2: g.point(14.5, 18))
        path.move(to: g.point(12, 3))
        path.addCurve(to: g.point(12, 21), control1: g.point(9.5, 5.5), control2: g.point(9.5, 18))
        return path
    }
}

struct PlusCircleFillIcon: View {

    let size: CGFloat
    let color: Color

    init(size: CGFloat = 24, color: Color) {
        self.size = size
        self.color = color
    }

    var body: some View {
        ZStack {
            PlusCircleFillCircleShape()
                .fill(color)
            PlusCircleFillPlusShape()
                .stroke(
                    Color.white,
                    style: StrokeStyle(lineWidth: 2 * (size / 24.0), lineCap: .round, lineJoin: .round)
                )
        }
        .frame(width: size, height: size)
    }
}

private struct PlusCircleFillCircleShape: Shape {

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let g = ViewBox24(rect)
        path.addEllipse(in: g.rect(x: 2, y: 2, width: 20, height: 20))
        return path
    }
}

private struct PlusCircleFillPlusShape: Shape {

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let g = ViewBox24(rect)
        path.move(to: g.point(12, 8))
        path.addLine(to: g.point(12, 16))
        path.move(to: g.point(8, 12))
        path.addLine(to: g.point(16, 12))
        return path
    }
}

struct PlusMagnifyingGlassIcon: View {

    let size: CGFloat
    let color: Color

    init(size: CGFloat = 18, color: Color) {
        self.size = size
        self.color = color
    }

    var body: some View {
        StrokeIcon(PlusMagnifyingGlassShape(), size: size, color: color)
    }
}

struct PlusMagnifyingGlassShape: Shape {

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let g = ViewBox24(rect)
        path.addEllipse(in: g.rect(x: 3.5, y: 3.5, width: 15, height: 15))
        path.move(to: g.point(21, 21))
        path.addLine(to: g.point(16.7, 16.7))
        path.move(to: g.point(11, 8))
        path.addLine(to: g.point(11, 14))
        path.move(to: g.point(8, 11))
        path.addLine(to: g.point(14, 11))
        return path
    }
}
