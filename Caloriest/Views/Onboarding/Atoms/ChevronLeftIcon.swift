import SwiftUI

struct ChevronLeftIcon: View {

    let size: CGFloat
    let color: Color

    init(size: CGFloat = 17, color: Color) {
        self.size = size
        self.color = color
    }

    var body: some View {
        StrokeIcon(ChevronLeftShape(), size: size, color: color)
    }
}

private struct ChevronLeftShape: Shape {

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let g = ViewBox24(rect)
        path.move(to: g.point(15, 18))
        path.addLine(to: g.point(9, 12))
        path.addLine(to: g.point(15, 6))
        return path
    }
}
