import SwiftUI

struct BoltFillIcon: View {

    let size: CGFloat
    let color: Color

    init(size: CGFloat = 22, color: Color) {
        self.size = size
        self.color = color
    }

    var body: some View {
        BoltFillShape()
            .fill(color)
            .frame(width: size, height: size)
    }
}

private struct BoltFillShape: Shape {

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let g = ViewBox24(rect)
        path.move(to: g.point(13, 2))
        path.addLine(to: g.point(4, 13))
        path.addLine(to: g.point(11, 13))
        path.addLine(to: g.point(11, 22))
        path.addLine(to: g.point(20, 11))
        path.addLine(to: g.point(13, 11))
        path.addLine(to: g.point(13, 2))
        path.closeSubpath()
        return path
    }
}
