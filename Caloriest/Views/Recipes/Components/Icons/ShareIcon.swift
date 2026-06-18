import SwiftUI

struct ShareIcon: View {

    let size: CGFloat
    let color: Color

    init(size: CGFloat = 20, color: Color) {
        self.size = size
        self.color = color
    }

    var body: some View {
        StrokeIcon(ShareShape(), size: size, color: color)
    }
}

private struct ShareShape: Shape {

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let g = ViewBox24(rect)
        path.move(to: g.point(12, 3))
        path.addLine(to: g.point(12, 15))
        path.move(to: g.point(7, 8))
        path.addLine(to: g.point(12, 3))
        path.addLine(to: g.point(17, 8))
        path.move(to: g.point(5, 14))
        path.addLine(to: g.point(5, 20))
        path.addLine(to: g.point(19, 20))
        path.addLine(to: g.point(19, 14))
        return path
    }
}
