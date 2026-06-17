import SwiftUI

struct FlameIcon: View {

    let size: CGFloat
    let color: Color

    init(size: CGFloat = 18, color: Color) {
        self.size = size
        self.color = color
    }

    var body: some View {
        FlameShape()
            .fill(color)
            .frame(width: size, height: size)
    }
}

private struct FlameShape: Shape {

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let g = ViewBox24(rect)
        path.move(to: g.point(12, 2.5))
        path.addCurve(
            to: g.point(17, 9),
            control1: g.point(13.5, 5.5),
            control2: g.point(17, 6.5)
        )
        path.addCurve(
            to: g.point(19, 14.5),
            control1: g.point(18.5, 11),
            control2: g.point(19, 12.7)
        )
        path.addCurve(
            to: g.point(12, 21.5),
            control1: g.point(19, 18.4),
            control2: g.point(15.9, 21.5)
        )
        path.addCurve(
            to: g.point(5, 14.5),
            control1: g.point(8.1, 21.5),
            control2: g.point(5, 18.4)
        )
        path.addCurve(
            to: g.point(8, 8),
            control1: g.point(5, 11.5),
            control2: g.point(6.5, 10)
        )
        path.addCurve(
            to: g.point(9.5, 12.5),
            control1: g.point(8.6, 9.8),
            control2: g.point(8.8, 11.6)
        )
        path.addCurve(
            to: g.point(12, 2.5),
            control1: g.point(10.5, 8.5),
            control2: g.point(10.5, 5)
        )
        path.closeSubpath()
        return path
    }
}
