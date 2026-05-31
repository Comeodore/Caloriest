import SwiftUI

struct ChevronDownIcon: View {

    let size: CGFloat
    let color: Color

    init(size: CGFloat = 13, color: Color) {
        self.size = size
        self.color = color
    }

    var body: some View {
        StrokeIcon(ChevronDownShape(), size: size, color: color)
    }
}

private struct ChevronDownShape: Shape {

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let g = ViewBox24(rect)
        path.move(to: g.point(6, 9))
        path.addLine(to: g.point(12, 15))
        path.addLine(to: g.point(18, 9))
        return path
    }
}
