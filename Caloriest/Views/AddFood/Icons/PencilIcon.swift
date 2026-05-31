import SwiftUI

struct PencilIcon: View {

    let size: CGFloat
    let color: Color

    init(size: CGFloat = 17, color: Color) {
        self.size = size
        self.color = color
    }

    var body: some View {
        StrokeIcon(PencilShape(), size: size, color: color)
    }
}

private struct PencilShape: Shape {

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let g = ViewBox24(rect)
        path.addArc(
            center: g.point(19, 5),
            radius: 2.835 * g.sx,
            startAngle: .degrees(225),
            endAngle: .degrees(45),
            clockwise: false
        )
        path.addLine(to: g.point(7.5, 20.5))
        path.addLine(to: g.point(2, 22))
        path.addLine(to: g.point(3.5, 16.5))
        path.closeSubpath()
        return path
    }
}
