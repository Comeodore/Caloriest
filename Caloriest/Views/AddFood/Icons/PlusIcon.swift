import SwiftUI

struct PlusIcon: View {

    let size: CGFloat
    let color: Color

    init(size: CGFloat = 18, color: Color) {
        self.size = size
        self.color = color
    }

    var body: some View {
        PlusShape()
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

private struct PlusShape: Shape {

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let sx = rect.width / 24.0
        let sy = rect.height / 24.0
        path.move(to: CGPoint(x: 12 * sx, y: 5 * sy))
        path.addLine(to: CGPoint(x: 12 * sx, y: 19 * sy))
        path.move(to: CGPoint(x: 5 * sx, y: 12 * sy))
        path.addLine(to: CGPoint(x: 19 * sx, y: 12 * sy))
        return path
    }
}
