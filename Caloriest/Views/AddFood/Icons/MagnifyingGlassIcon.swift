import SwiftUI

struct MagnifyingGlassIcon: View {

    let size: CGFloat
    let color: Color

    init(size: CGFloat = 18, color: Color) {
        self.size = size
        self.color = color
    }

    var body: some View {
        StrokeIcon(MagnifyingGlassShape(), size: size, color: color)
    }
}

private struct MagnifyingGlassShape: Shape {

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let g = ViewBox24(rect)
        path.addEllipse(in: g.rect(x: 11 - 7.5, y: 11 - 7.5, width: 15, height: 15))
        path.move(to: g.point(21, 21))
        path.addLine(to: g.point(16.7, 16.7))
        return path
    }
}
