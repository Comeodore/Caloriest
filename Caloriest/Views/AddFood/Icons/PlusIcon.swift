import SwiftUI

struct PlusIcon: View {

    let size: CGFloat
    let color: Color

    init(size: CGFloat = 18, color: Color) {
        self.size = size
        self.color = color
    }

    var body: some View {
        StrokeIcon(PlusShape(), size: size, color: color)
    }
}

private struct PlusShape: Shape {

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let g = ViewBox24(rect)
        path.move(to: g.point(12, 5))
        path.addLine(to: g.point(12, 19))
        path.move(to: g.point(5, 12))
        path.addLine(to: g.point(19, 12))
        return path
    }
}
