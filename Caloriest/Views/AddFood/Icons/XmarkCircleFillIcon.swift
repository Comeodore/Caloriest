import SwiftUI

struct XmarkCircleFillIcon: View {

    let size: CGFloat
    let color: Color

    init(size: CGFloat = 17, color: Color) {
        self.size = size
        self.color = color
    }

    var body: some View {
        ZStack {
            XmarkCircleFillCircleShape()
                .fill(color)
            XmarkCircleFillCrossShape()
                .stroke(Color.black, style: .viewBox24Round(size: size))
                .blendMode(.destinationOut)
        }
        .compositingGroup()
        .frame(width: size, height: size)
    }
}

private struct XmarkCircleFillCircleShape: Shape {

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let g = ViewBox24(rect)
        path.addEllipse(in: g.rect(x: 2, y: 2, width: 20, height: 20))
        return path
    }
}

private struct XmarkCircleFillCrossShape: Shape {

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
