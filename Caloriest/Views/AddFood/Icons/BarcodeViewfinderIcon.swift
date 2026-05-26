import SwiftUI

struct BarcodeViewfinderIcon: View {

    let size: CGFloat
    let color: Color

    init(size: CGFloat = 22, color: Color) {
        self.size = size
        self.color = color
    }

    var body: some View {
        BarcodeViewfinderShape()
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

private struct BarcodeViewfinderShape: Shape {

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let sx = rect.width / 24.0
        let sy = rect.height / 24.0

        path.move(to: CGPoint(x: 3 * sx, y: 8 * sy))
        path.addLine(to: CGPoint(x: 3 * sx, y: 5 * sy))
        path.addArc(
            tangent1End: CGPoint(x: 3 * sx, y: 3 * sy),
            tangent2End: CGPoint(x: 5 * sx, y: 3 * sy),
            radius: 2 * sx
        )
        path.addLine(to: CGPoint(x: 8 * sx, y: 3 * sy))

        path.move(to: CGPoint(x: 16 * sx, y: 3 * sy))
        path.addLine(to: CGPoint(x: 19 * sx, y: 3 * sy))
        path.addArc(
            tangent1End: CGPoint(x: 21 * sx, y: 3 * sy),
            tangent2End: CGPoint(x: 21 * sx, y: 5 * sy),
            radius: 2 * sx
        )
        path.addLine(to: CGPoint(x: 21 * sx, y: 8 * sy))

        path.move(to: CGPoint(x: 21 * sx, y: 16 * sy))
        path.addLine(to: CGPoint(x: 21 * sx, y: 19 * sy))
        path.addArc(
            tangent1End: CGPoint(x: 21 * sx, y: 21 * sy),
            tangent2End: CGPoint(x: 19 * sx, y: 21 * sy),
            radius: 2 * sx
        )
        path.addLine(to: CGPoint(x: 16 * sx, y: 21 * sy))

        path.move(to: CGPoint(x: 8 * sx, y: 21 * sy))
        path.addLine(to: CGPoint(x: 5 * sx, y: 21 * sy))
        path.addArc(
            tangent1End: CGPoint(x: 3 * sx, y: 21 * sy),
            tangent2End: CGPoint(x: 3 * sx, y: 19 * sy),
            radius: 2 * sx
        )
        path.addLine(to: CGPoint(x: 3 * sx, y: 16 * sy))

        for x in [7, 10, 13, 16] {
            let xx = CGFloat(x) * sx
            path.move(to: CGPoint(x: xx, y: 8 * sy))
            path.addLine(to: CGPoint(x: xx, y: 16 * sy))
        }

        return path
    }
}
