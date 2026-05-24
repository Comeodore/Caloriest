import SwiftUI

struct ChevronDownIcon: View {

    let size: CGFloat
    let color: Color

    init(size: CGFloat = 13, color: Color) {
        self.size = size
        self.color = color
    }

    var body: some View {
        ChevronDownShape()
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

private struct ChevronDownShape: Shape {

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let sx = rect.width / 24.0
        let sy = rect.height / 24.0
        path.move(to: CGPoint(x: 6 * sx, y: 9 * sy))
        path.addLine(to: CGPoint(x: 12 * sx, y: 15 * sy))
        path.addLine(to: CGPoint(x: 18 * sx, y: 9 * sy))
        return path
    }
}
