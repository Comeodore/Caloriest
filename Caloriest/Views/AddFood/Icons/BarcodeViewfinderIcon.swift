import SwiftUI

struct BarcodeViewfinderIcon: View {

    let size: CGFloat
    let color: Color

    init(size: CGFloat = 22, color: Color) {
        self.size = size
        self.color = color
    }

    var body: some View {
        StrokeIcon(BarcodeViewfinderShape(), size: size, color: color)
    }
}

private struct BarcodeViewfinderShape: Shape {

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let g = ViewBox24(rect)

        path.move(to: g.point(3, 8))
        path.addLine(to: g.point(3, 5))
        path.addArc(tangent1End: g.point(3, 3), tangent2End: g.point(5, 3), radius: 2 * g.sx)
        path.addLine(to: g.point(8, 3))

        path.move(to: g.point(16, 3))
        path.addLine(to: g.point(19, 3))
        path.addArc(tangent1End: g.point(21, 3), tangent2End: g.point(21, 5), radius: 2 * g.sx)
        path.addLine(to: g.point(21, 8))

        path.move(to: g.point(21, 16))
        path.addLine(to: g.point(21, 19))
        path.addArc(tangent1End: g.point(21, 21), tangent2End: g.point(19, 21), radius: 2 * g.sx)
        path.addLine(to: g.point(16, 21))

        path.move(to: g.point(8, 21))
        path.addLine(to: g.point(5, 21))
        path.addArc(tangent1End: g.point(3, 21), tangent2End: g.point(3, 19), radius: 2 * g.sx)
        path.addLine(to: g.point(3, 16))

        for x in [7.5, 10.5, 13.5, 16.5] as [CGFloat] {
            path.move(to: g.point(x, 8))
            path.addLine(to: g.point(x, 16))
        }

        return path
    }
}
