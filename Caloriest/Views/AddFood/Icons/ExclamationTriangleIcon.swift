import SwiftUI

struct ExclamationTriangleIcon: View {

    let size: CGFloat
    let color: Color

    init(size: CGFloat = 16, color: Color) {
        self.size = size
        self.color = color
    }

    var body: some View {
        ZStack {
            ExclamationTriangleShape()
                .fill(color)
            ExclamationTriangleMarkShape()
                .fill(Color.white)
        }
        .frame(width: size, height: size)
    }
}

private struct ExclamationTriangleShape: Shape {

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let g = ViewBox24(rect)
        path.move(to: g.point(12, 3))
        path.addLine(to: g.point(22, 20))
        path.addLine(to: g.point(2, 20))
        path.closeSubpath()
        return path
    }
}

private struct ExclamationTriangleMarkShape: Shape {

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let g = ViewBox24(rect)
        path.addRect(g.rect(x: 11.1, y: 9, width: 1.8, height: 6))
        path.addEllipse(in: g.rect(x: 11, y: 16.4, width: 2, height: 2))
        return path
    }
}
