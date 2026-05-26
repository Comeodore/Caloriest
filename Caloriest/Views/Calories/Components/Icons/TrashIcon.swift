import SwiftUI

struct TrashIcon: View {

    let size: CGFloat
    let color: Color

    init(size: CGFloat = 18, color: Color) {
        self.size = size
        self.color = color
    }

    var body: some View {
        TrashShape()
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

private struct TrashShape: Shape {

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let sx = rect.width / 24.0
        let sy = rect.height / 24.0

        path.move(to: CGPoint(x: 3 * sx, y: 6 * sy))
        path.addLine(to: CGPoint(x: 21 * sx, y: 6 * sy))

        path.move(to: CGPoint(x: 8 * sx, y: 6 * sy))
        path.addLine(to: CGPoint(x: 8 * sx, y: 4 * sy))
        path.addArc(
            tangent1End: CGPoint(x: 8 * sx, y: 2 * sy),
            tangent2End: CGPoint(x: 10 * sx, y: 2 * sy),
            radius: 2 * sx
        )
        path.addLine(to: CGPoint(x: 14 * sx, y: 2 * sy))
        path.addArc(
            tangent1End: CGPoint(x: 16 * sx, y: 2 * sy),
            tangent2End: CGPoint(x: 16 * sx, y: 4 * sy),
            radius: 2 * sx
        )
        path.addLine(to: CGPoint(x: 16 * sx, y: 6 * sy))

        path.move(to: CGPoint(x: 19 * sx, y: 6 * sy))
        path.addLine(to: CGPoint(x: 18 * sx, y: 20 * sy))
        path.addArc(
            tangent1End: CGPoint(x: 18 * sx, y: 22 * sy),
            tangent2End: CGPoint(x: 16 * sx, y: 22 * sy),
            radius: 2 * sx
        )
        path.addLine(to: CGPoint(x: 8 * sx, y: 22 * sy))
        path.addArc(
            tangent1End: CGPoint(x: 6 * sx, y: 22 * sy),
            tangent2End: CGPoint(x: 6 * sx, y: 20 * sy),
            radius: 2 * sx
        )
        path.addLine(to: CGPoint(x: 5 * sx, y: 6 * sy))

        return path
    }
}
