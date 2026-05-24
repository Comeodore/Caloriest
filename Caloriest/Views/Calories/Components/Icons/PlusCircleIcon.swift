import SwiftUI

struct PlusCircleIcon: View {

    let size: CGFloat
    let color: Color

    init(size: CGFloat = 17, color: Color) {
        self.size = size
        self.color = color
    }

    var body: some View {
        PlusCircleShape()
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

private struct PlusCircleShape: Shape {

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let sx = rect.width / 24.0
        let sy = rect.height / 24.0
        path.addEllipse(in: CGRect(x: 3 * sx, y: 3 * sy, width: 18 * sx, height: 18 * sy))
        path.move(to: CGPoint(x: 12 * sx, y: 8 * sy))
        path.addLine(to: CGPoint(x: 12 * sx, y: 16 * sy))
        path.move(to: CGPoint(x: 8 * sx, y: 12 * sy))
        path.addLine(to: CGPoint(x: 16 * sx, y: 12 * sy))
        return path
    }
}
