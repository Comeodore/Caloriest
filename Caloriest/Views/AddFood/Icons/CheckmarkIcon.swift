import SwiftUI

struct CheckmarkIcon: View {

    let size: CGFloat
    let color: Color

    init(size: CGFloat = 18, color: Color) {
        self.size = size
        self.color = color
    }

    var body: some View {
        StrokeIcon(CheckmarkShape(), size: size, color: color)
    }
}

private struct CheckmarkShape: Shape {

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let g = ViewBox24(rect)
        path.move(to: g.point(4, 12))
        path.addLine(to: g.point(10, 18))
        path.addLine(to: g.point(20, 6))
        return path
    }
}
