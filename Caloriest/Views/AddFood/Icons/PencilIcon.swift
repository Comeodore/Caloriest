import SwiftUI

struct PencilIcon: View {

    let size: CGFloat
    let color: Color

    init(size: CGFloat = 17, color: Color) {
        self.size = size
        self.color = color
    }

    var body: some View {
        PencilShape()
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

private struct PencilShape: Shape {

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let sx = rect.width / 24.0
        let sy = rect.height / 24.0
        path.addArc(
            center: CGPoint(x: 19 * sx, y: 5 * sy),
            radius: 2.835 * sx,
            startAngle: .degrees(225),
            endAngle: .degrees(45),
            clockwise: false
        )
        path.addLine(to: CGPoint(x: 7.5 * sx, y: 20.5 * sy))
        path.addLine(to: CGPoint(x: 2 * sx, y: 22 * sy))
        path.addLine(to: CGPoint(x: 3.5 * sx, y: 16.5 * sy))
        path.closeSubpath()
        return path
    }
}
