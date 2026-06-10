import SwiftUI

struct GeminiSparkIcon: View {

    let size: CGFloat
    let gradient: LinearGradient

    init(size: CGFloat = 16, gradient: LinearGradient = AppColor.geminiSparkGradient) {
        self.size = size
        self.gradient = gradient
    }

    var body: some View {
        GeminiSparkShape()
            .fill(gradient)
            .frame(width: size, height: size)
    }
}

private struct GeminiSparkShape: Shape {

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let center = CGPoint(x: rect.midX, y: rect.midY)
        let outer = min(rect.width, rect.height) / 2
        let pinch = outer * 0.30

        let top = CGPoint(x: center.x, y: center.y - outer)
        let right = CGPoint(x: center.x + outer, y: center.y)
        let bottom = CGPoint(x: center.x, y: center.y + outer)
        let left = CGPoint(x: center.x - outer, y: center.y)

        let topRight = CGPoint(x: center.x + pinch, y: center.y - pinch)
        let bottomRight = CGPoint(x: center.x + pinch, y: center.y + pinch)
        let bottomLeft = CGPoint(x: center.x - pinch, y: center.y + pinch)
        let topLeft = CGPoint(x: center.x - pinch, y: center.y - pinch)

        path.move(to: top)
        path.addQuadCurve(to: right, control: topRight)
        path.addQuadCurve(to: bottom, control: bottomRight)
        path.addQuadCurve(to: left, control: bottomLeft)
        path.addQuadCurve(to: top, control: topLeft)
        path.closeSubpath()
        return path
    }
}
