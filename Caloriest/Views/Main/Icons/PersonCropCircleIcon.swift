import SwiftUI

struct PersonCropCircleIcon: View {

    let size: CGFloat
    let color: Color

    init(size: CGFloat = 24, color: Color) {
        self.size = size
        self.color = color
    }

    var body: some View {
        PersonCropCircleShape()
            .stroke(
                color,
                style: StrokeStyle(
                    lineWidth: 1.8 * (size / 24.0),
                    lineCap: .round,
                    lineJoin: .round
                )
            )
            .frame(width: size, height: size)
    }
}

private struct PersonCropCircleShape: Shape {

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let sx = rect.width / 24.0
        let sy = rect.height / 24.0
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            CGPoint(x: x * sx, y: y * sy)
        }
        path.addEllipse(
            in: CGRect(
                x: 3 * sx,
                y: 3 * sy,
                width: 18 * sx,
                height: 18 * sy
            )
        )
        path.addEllipse(
            in: CGRect(
                x: 9 * sx,
                y: 7 * sy,
                width: 6 * sx,
                height: 6 * sy
            )
        )
        path.move(to: p(5.5, 19))
        path.addCurve(
            to: p(18.5, 19),
            control1: p(8.69, 14.56),
            control2: p(15.31, 14.56)
        )
        return path
    }
}
