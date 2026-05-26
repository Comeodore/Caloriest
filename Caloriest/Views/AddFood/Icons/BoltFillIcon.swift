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
        let sx = rect.width / 24.0
        let sy = rect.height / 24.0
        path.move(to: CGPoint(x: 13 * sx, y: 2 * sy))
        path.addLine(to: CGPoint(x: 4 * sx, y: 13 * sy))
        path.addLine(to: CGPoint(x: 11 * sx, y: 13 * sy))
        path.addLine(to: CGPoint(x: 11 * sx, y: 22 * sy))
        path.addLine(to: CGPoint(x: 20 * sx, y: 11 * sy))
        path.addLine(to: CGPoint(x: 13 * sx, y: 11 * sy))
        path.addLine(to: CGPoint(x: 13 * sx, y: 2 * sy))
        path.closeSubpath()
        return path
    }
}
