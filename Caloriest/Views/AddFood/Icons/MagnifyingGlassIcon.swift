import SwiftUI

struct MagnifyingGlassIcon: View {

    let size: CGFloat
    let color: Color

    init(size: CGFloat = 18, color: Color) {
        self.size = size
        self.color = color
    }

    var body: some View {
        MagnifyingGlassShape()
            .stroke(
                color,
                style: StrokeStyle(
                    lineWidth: 1.8 * (size / 24.0),
                    lineCap: .round,
                    lineJoin: .round
                )
            )
            .frame(width: size, height: size)
    }
}

private struct MagnifyingGlassShape: Shape {

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let sx = rect.width / 24.0
        let sy = rect.height / 24.0
        path.addEllipse(in: CGRect(
            x: (11 - 7.5) * sx,
            y: (11 - 7.5) * sy,
            width: 15 * sx,
            height: 15 * sy
        ))
        path.move(to: CGPoint(x: 21 * sx, y: 21 * sy))
        path.addLine(to: CGPoint(x: 16.7 * sx, y: 16.7 * sy))
        return path
    }
}
