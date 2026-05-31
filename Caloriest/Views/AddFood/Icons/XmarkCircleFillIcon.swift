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
                .stroke(crossColor, style: .viewBox24Round(size: size))
        }
        .frame(width: size, height: size)
    }
}

private struct XmarkCrossShape: Shape {

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let g = ViewBox24(rect)
        path.move(to: g.point(15, 9))
        path.addLine(to: g.point(9, 15))
        path.move(to: g.point(9, 9))
        path.addLine(to: g.point(15, 15))
        return path
    }
}
