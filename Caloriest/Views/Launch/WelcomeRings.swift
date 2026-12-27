import SwiftUI

struct WelcomeRings: View {

    let shown: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var settled: Bool {
        shown || reduceMotion
    }

    var body: some View {
        GrowingRings(growth: settled ? 1 : 0, shown: shown, drawn: settled)
            .animation(AppMotion.welcomeGrow, value: shown)
            .mask {
                fade
                    .overlay(Color.black.opacity(settled ? 0 : 1))
                    .animation(AppMotion.welcomeGrow, value: shown)
            }
            .allowsHitTesting(false)
    }

    private var fade: some View {
        LinearGradient(
            stops: [
                .init(color: .black, location: 0),
                .init(color: .black, location: 0.4),
                .init(color: .clear, location: 0.58)
            ],
            startPoint: .top,
            endPoint: .bottom
        )
    }
}

private struct GrowingRings: View, Animatable {

    private struct Ring: Identifiable {
        let id: Int
        let color: Color
        let fraction: Double
        let stroke: CGFloat
        let radius: CGFloat
    }

    private static let sideToWidth: CGFloat = 1.12
    private static let centerX: CGFloat = 0.8
    private static let centerY: CGFloat = 0.33
    private static let outerStroke: CGFloat = 0.075
    private static let innerStroke: CGFloat = 0.034
    private static let gap: CGFloat = 0.026

    var growth: Double
    let shown: Bool
    let drawn: Bool

    var animatableData: Double {
        get { growth }
        set { growth = newValue }
    }

    var body: some View {
        GeometryReader { proxy in
            let size = proxy.size
            let rings = Self.rings(side: size.width * Self.sideToWidth)
            ZStack {
                ForEach(rings.reversed()) { ring in
                    ringView(ring, outerRadius: rings[0].radius)
                }
            }
            .position(
                x: size.width * between(0.5, Self.centerX),
                y: size.height * between(0.5, Self.centerY)
            )
        }
    }

    private func ringView(_ ring: Ring, outerRadius: CGFloat) -> some View {
        let mark = LaunchRingGeometry.mark
        let isOuter = ring.id == 0
        let scale = between(mark.scaledRadius / outerRadius, 1)
        let finalStart = -90 + Angle.radians(asin(ring.stroke / 2 / ring.radius)).degrees
        return WelcomeRing(
            drawn: drawn ? 1 : 0,
            radius: ring.radius * scale,
            stroke: isOuter ? between(mark.scaledStroke, ring.stroke) : ring.stroke * scale,
            startDegrees: isOuter ? between(mark.arcRotationDegrees, finalStart) : finalStart,
            startSweep: isOuter ? mark.sweep : 0,
            sweep: ring.fraction,
            color: ring.color,
            isMark: isOuter,
            markShare: isOuter ? 1 - growth : 0
        )
        .animation(AppMotion.welcomeRing(ring.id), value: shown)
    }

    private func between(_ start: Double, _ end: Double) -> Double {
        start + (end - start) * growth
    }

    private static func rings(side: CGFloat) -> [Ring] {
        let outer = side * outerStroke
        let inner = side * innerStroke
        let step = inner + side * gap
        let firstRadius = side / 2 - outer - side * gap - inner / 2
        return [
            Ring(id: 0, color: AppColor.accentCalories, fraction: 0.72, stroke: outer, radius: (side - outer) / 2),
            Ring(id: 1, color: AppColor.accentProtein, fraction: 0.56, stroke: inner, radius: firstRadius),
            Ring(id: 2, color: AppColor.accentFat, fraction: 0.48, stroke: inner, radius: firstRadius - step),
            Ring(id: 3, color: AppColor.accentCarbs, fraction: 0.64, stroke: inner, radius: firstRadius - step * 2)
        ]
    }
}

private struct WelcomeRing: View, Animatable {

    private static let trackOpacity: Double = 0.14

    var drawn: Double
    let radius: CGFloat
    let stroke: CGFloat
    let startDegrees: Double
    let startSweep: Double
    let sweep: Double
    let color: Color
    let isMark: Bool
    let markShare: Double

    var animatableData: Double {
        get { drawn }
        set { drawn = newValue }
    }

    var body: some View {
        RingPair(
            ring: RingFace.Ring(
                radius: radius,
                stroke: stroke,
                sweep: startSweep + (sweep - startSweep) * drawn,
                opacity: isMark ? 1 : drawn,
                startDegrees: startDegrees
            ),
            track: color.opacity(Self.trackOpacity),
            fill: color,
            markShare: markShare
        )
    }
}
