import SwiftUI

struct ChevronLeftIcon: View {

    let size: CGFloat

    let color: Color

    init(size: CGFloat = 17, color: Color) {
        self.size = size
        self.color = color
    }

    var body: some View {
        ChevronLeftShape()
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

private struct ChevronLeftShape: Shape {

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let sx = rect.width / 24.0
        let sy = rect.height / 24.0
        path.move(to: CGPoint(x: 15 * sx, y: 18 * sy))
        path.addLine(to: CGPoint(x: 9 * sx, y: 12 * sy))
        path.addLine(to: CGPoint(x: 15 * sx, y: 6 * sy))
        return path
    }
}
