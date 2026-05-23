import SwiftUI

struct FlameIcon: View {

    let size: CGFloat
    let color: Color
    let filled: Bool

    init(size: CGFloat = 24, color: Color, filled: Bool = false) {
        self.size = size
        self.color = color
        self.filled = filled
    }

    var body: some View {
        Group {
            if filled {
                FlameShape()
                    .fill(color)
            } else {
                FlameShape()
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

private struct FlameShape: Shape {

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let sx = rect.width / 24.0
        let sy = rect.height / 24.0
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            CGPoint(x: x * sx, y: y * sy)
        }
        path.move(to: p(8.5, 14.5))
        path.addCurve(
            to: p(11, 12),
            control1: p(9.881, 14.5),
            control2: p(11, 13.381)
        )
        path.addCurve(
            to: p(10, 9),
            control1: p(11, 10.62),
            control2: p(10.5, 10)
        )
        path.addCurve(
            to: p(12, 3),
            control1: p(8.928, 6.857),
            control2: p(9.776, 4.946)
        )
        path.addCurve(
            to: p(16, 9.5),
            control1: p(12.5, 5.5),
            control2: p(14, 7.9)
        )
        path.addCurve(
            to: p(19, 15),
            control1: p(18, 11.1),
            control2: p(19, 13)
        )
        path.addCurve(
            to: p(12, 22),
            control1: p(19, 18.866),
            control2: p(15.866, 22)
        )
        path.addCurve(
            to: p(5, 15),
            control1: p(8.134, 22),
            control2: p(5, 18.866)
        )
        path.addCurve(
            to: p(6, 12),
            control1: p(5, 13.847),
            control2: p(5.433, 12.706)
        )
        path.addCurve(
            to: p(8.5, 14.5),
            control1: p(6, 13.381),
            control2: p(7.119, 14.5)
        )
        path.closeSubpath()
        return path
    }
}
