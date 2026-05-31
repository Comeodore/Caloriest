import SwiftUI

struct PlusCircleIcon: View {

    let size: CGFloat
    let color: Color

    init(size: CGFloat = 17, color: Color) {
        self.size = size
        self.color = color
    }

    var body: some View {
        StrokeIcon(PlusCircleShape(), size: size, color: color)
    }
}

private struct PlusCircleShape: Shape {

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let g = ViewBox24(rect)
        path.addEllipse(in: g.rect(x: 3, y: 3, width: 18, height: 18))
        path.move(to: g.point(12, 8))
        path.addLine(to: g.point(12, 16))
        path.move(to: g.point(8, 12))
        path.addLine(to: g.point(16, 12))
        return path
    }
}
