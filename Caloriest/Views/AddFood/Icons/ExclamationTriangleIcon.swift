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
        let sx = rect.width / 24.0
        let sy = rect.height / 24.0
        path.move(to: CGPoint(x: 12 * sx, y: 3 * sy))
        path.addLine(to: CGPoint(x: 22 * sx, y: 20 * sy))
        path.addLine(to: CGPoint(x: 2 * sx, y: 20 * sy))
        path.closeSubpath()
        return path
    }
}

private struct ExclamationTriangleMarkShape: Shape {

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let sx = rect.width / 24.0
        let sy = rect.height / 24.0
        path.addRect(CGRect(
            x: 11.1 * sx,
            y: 9 * sy,
            width: 1.8 * sx,
            height: 6 * sy
        ))
        path.addEllipse(in: CGRect(
            x: 11 * sx,
            y: 16.4 * sy,
            width: 2 * sx,
            height: 2 * sy
        ))
        return path
    }
}
