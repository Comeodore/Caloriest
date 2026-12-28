import SwiftUI

struct PencilIcon: View {

    static let size: CGFloat = 25
    private static let lineWidth: CGFloat = 1.7

    var body: some View {
        PencilOutline()
            .stroke(style: StrokeStyle(lineWidth: Self.lineWidth, lineCap: .round, lineJoin: .round))
            .padding(Self.lineWidth / 2)
            .frame(width: Self.size, height: Self.size)
    }
}

private struct PencilOutline: Shape {

    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: 0, y: 1))
        path.addLine(to: CGPoint(x: 0.09, y: 0.69))
        path.addLine(to: CGPoint(x: 0.71, y: 0.07))
        path.addArc(
            center: CGPoint(x: 0.82, y: 0.18),
            radius: 0.11 * 2.squareRoot(),
            startAngle: .degrees(-135),
            endAngle: .degrees(45),
            clockwise: false
        )
        path.addLine(to: CGPoint(x: 0.31, y: 0.91))
        path.closeSubpath()
        path.move(to: CGPoint(x: 0.6, y: 0.18))
        path.addLine(to: CGPoint(x: 0.82, y: 0.4))
        return path.applying(
            CGAffineTransform(translationX: rect.minX, y: rect.minY).scaledBy(x: rect.width, y: rect.height)
        )
    }
}
