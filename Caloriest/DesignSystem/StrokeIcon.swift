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

struct StrokeIcon<S: Shape>: View {

    let shape: S
    let size: CGFloat
    let color: Color

    init(_ shape: S, size: CGFloat, color: Color) {
        self.shape = shape
        self.size = size
        self.color = color
    }

    var body: some View {
        shape
            .stroke(color, style: .viewBox24Round(size: size))
            .frame(width: size, height: size)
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

struct ChevronRightShape: Shape {

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let g = ViewBox24(rect)
        path.move(to: g.point(9, 18))
        path.addLine(to: g.point(15, 12))
        path.addLine(to: g.point(9, 6))
        return path
    }
}
