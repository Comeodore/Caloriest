import SwiftUI

struct ViewBox24 {

    let sx: CGFloat
    let sy: CGFloat

    init(_ rect: CGRect) {
        sx = rect.width / 24.0
        sy = rect.height / 24.0
    }

    func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
        CGPoint(x: x * sx, y: y * sy)
    }

    func rect(x: CGFloat, y: CGFloat, width: CGFloat, height: CGFloat) -> CGRect {
        CGRect(x: x * sx, y: y * sy, width: width * sx, height: height * sy)
    }
}

extension StrokeStyle {

    static func viewBox24Round(size: CGFloat) -> StrokeStyle {
        StrokeStyle(
            lineWidth: 1.8 * (size / 24.0),
            lineCap: .round,
            lineJoin: .round
        )
    }
}

struct MinusShape: Shape {

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let g = ViewBox24(rect)
        path.move(to: g.point(5, 12))
        path.addLine(to: g.point(19, 12))
        return path
    }
}
