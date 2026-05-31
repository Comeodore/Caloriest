import SwiftUI

struct TrashIcon: View {

    let size: CGFloat
    let color: Color

    init(size: CGFloat = 18, color: Color) {
        self.size = size
        self.color = color
    }

    var body: some View {
        StrokeIcon(TrashShape(), size: size, color: color)
    }
}

private struct TrashShape: Shape {

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let g = ViewBox24(rect)

        path.move(to: g.point(3, 6))
        path.addLine(to: g.point(21, 6))

        path.move(to: g.point(8, 6))
        path.addLine(to: g.point(8, 4))
        path.addArc(tangent1End: g.point(8, 2), tangent2End: g.point(10, 2), radius: 2 * g.sx)
        path.addLine(to: g.point(14, 2))
        path.addArc(tangent1End: g.point(16, 2), tangent2End: g.point(16, 4), radius: 2 * g.sx)
        path.addLine(to: g.point(16, 6))

        path.move(to: g.point(19, 6))
        path.addLine(to: g.point(18, 20))
        path.addArc(tangent1End: g.point(18, 22), tangent2End: g.point(16, 22), radius: 2 * g.sx)
        path.addLine(to: g.point(8, 22))
        path.addArc(tangent1End: g.point(6, 22), tangent2End: g.point(6, 20), radius: 2 * g.sx)
        path.addLine(to: g.point(5, 6))

        return path
    }
}
