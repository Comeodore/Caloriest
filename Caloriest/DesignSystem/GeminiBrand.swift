import SwiftUI

enum GeminiGradient {

    static var linear: LinearGradient {
        LinearGradient(
            stops: [
                .init(color: AppColor.geminiGradBlue, location: 0),
                .init(color: AppColor.geminiGradPurple, location: 0.52),
                .init(color: AppColor.geminiGradRose, location: 1)
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    static func conic(angle: Angle) -> AngularGradient {
        AngularGradient(
            colors: [
                AppColor.geminiGradBlue,
                AppColor.geminiGradPurple,
                AppColor.geminiGradRose,
                AppColor.geminiGradPurple,
                AppColor.geminiGradBlue
            ],
            center: .center,
            angle: angle
        )
    }

    static func spinAngle(at date: Date) -> Angle {
        let progress = ShimmerTiming.progress(
            at: date.timeIntervalSinceReferenceDate,
            period: AppMotion.Duration.geminiBorderSpin
        )
        return .degrees(progress * 360)
    }
}

struct GeminiSparkle: View {

    var size: CGFloat = 13
    var pulsing: Bool = false

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        if pulsing, !reduceMotion {
            TimelineView(.animation) { context in
                mark(dimmed: pulsePhase(at: context.date))
            }
        } else {
            mark(dimmed: 0)
        }
    }

    private func mark(dimmed: Double) -> some View {
        GeminiSparkleShape()
            .stroke(
                GeminiGradient.linear,
                style: StrokeStyle(lineWidth: size * 2.1 / 24, lineJoin: .round)
            )
            .frame(width: size, height: size)
            .opacity(1 - 0.45 * dimmed)
            .scaleEffect(1 - 0.14 * dimmed)
            .accessibilityHidden(true)
    }

    private func pulsePhase(at date: Date) -> Double {
        let progress = ShimmerTiming.progress(
            at: date.timeIntervalSinceReferenceDate,
            period: AppMotion.Duration.geminiSparkPulse
        )
        return (1 - cos(progress * 2 * .pi)) / 2
    }
}

private struct GeminiSparkleShape: Shape {

    func path(in rect: CGRect) -> Path {
        let unit = rect.width / 24
        var path = Path()
        addStar(
            to: &path,
            points: [
                (12, 3), (13.6, 7.4), (18, 9), (13.6, 10.6),
                (12, 15), (10.4, 10.6), (6, 9), (10.4, 7.4)
            ],
            unit: unit,
            origin: rect.origin
        )
        addStar(
            to: &path,
            points: [
                (19, 14), (19.8, 16.2), (22, 17), (19.8, 17.8),
                (19, 20), (18.2, 17.8), (16, 17), (18.2, 16.2)
            ],
            unit: unit,
            origin: rect.origin
        )
        return path
    }

    private func addStar(
        to path: inout Path,
        points: [(CGFloat, CGFloat)],
        unit: CGFloat,
        origin: CGPoint
    ) {
        guard let first = points.first else { return }
        path.move(to: CGPoint(x: origin.x + first.0 * unit, y: origin.y + first.1 * unit))
        for point in points.dropFirst() {
            path.addLine(to: CGPoint(x: origin.x + point.0 * unit, y: origin.y + point.1 * unit))
        }
        path.closeSubpath()
    }
}
