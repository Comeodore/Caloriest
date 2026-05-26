import SwiftUI

struct XmarkCircleFillIcon: View {

    let size: CGFloat
    let fillColor: Color
    let crossColor: Color

    init(
        size: CGFloat = 17,
        fillColor: Color,
        crossColor: Color = .white
    ) {
        self.size = size
        self.fillColor = fillColor
        self.crossColor = crossColor
    }

    var body: some View {
        ZStack {
            Circle()
                .fill(fillColor)
            XmarkCrossShape()
                .stroke(
                    crossColor,
                    style: StrokeStyle(
                        lineWidth: 1.8 * (size / 24.0),
                        lineCap: .round,
                        lineJoin: .round
                    )
                )
        }
        .frame(width: size, height: size)
    }
}

private struct XmarkCrossShape: Shape {

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let sx = rect.width / 24.0
        let sy = rect.height / 24.0
        path.move(to: CGPoint(x: 15 * sx, y: 9 * sy))
        path.addLine(to: CGPoint(x: 9 * sx, y: 15 * sy))
        path.move(to: CGPoint(x: 9 * sx, y: 9 * sy))
        path.addLine(to: CGPoint(x: 15 * sx, y: 15 * sy))
        return path
    }
}
