import SwiftUI

struct CheckmarkCircleFillIcon: View {

    let size: CGFloat
    let color: Color

    init(size: CGFloat = 24, color: Color) {
        self.size = size
        self.color = color
    }

    var body: some View {
        ZStack {
            CheckmarkCircleFillCircleShape()
                .fill(color)
            CheckmarkCircleFillCheckShape()
                .stroke(
                    Color.white,
                    style: StrokeStyle(lineWidth: 2 * (size / 24.0), lineCap: .round, lineJoin: .round)
                )
        }
        .frame(width: size, height: size)
    }
}

private struct CheckmarkCircleFillCircleShape: Shape {

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let g = ViewBox24(rect)
        path.addEllipse(in: g.rect(x: 2, y: 2, width: 20, height: 20))
        return path
    }
}

private struct CheckmarkCircleFillCheckShape: Shape {

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let g = ViewBox24(rect)
        path.move(to: g.point(8, 12.2))
        path.addLine(to: g.point(11, 15.2))
        path.addLine(to: g.point(16, 9))
        return path
    }
}
