import SwiftUI

struct XmarkIcon: View {

    let size: CGFloat
    let color: Color

    init(size: CGFloat = 18, color: Color) {
        self.size = size
        self.color = color
    }

    var body: some View {
        StrokeIcon(XmarkShape(), size: size, color: color)
    }
}

private struct XmarkShape: Shape {

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let g = ViewBox24(rect)
        path.move(to: g.point(6, 6))
        path.addLine(to: g.point(18, 18))
        path.move(to: g.point(18, 6))
        path.addLine(to: g.point(6, 18))
        return path
    }
}
