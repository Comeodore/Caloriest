import SwiftUI

nonisolated struct RingFace: Equatable {

    private static let settledProgress: Double = 0.95
    private static let tip: Double = 0.012

    struct Ring: Equatable {
        var radius: CGFloat
        var stroke: CGFloat
        var sweep: Double
        var opacity: Double = 1
        var arcThickness: Double = 1
        var startDegrees: Double = LaunchRingGeometry.mark.arcRotationDegrees

        func mixed(with other: Ring, by share: Double) -> Ring {
            let mixedSweep = sweep + (other.sweep - sweep) * RingFace.settled(at: share)
            return Ring(
                radius: radius + (other.radius - radius) * share,
                stroke: stroke + (other.stroke - stroke) * share,
                sweep: mixedSweep,
                opacity: opacity + (other.opacity - opacity) * share,
                arcThickness: other.sweep > 0 ? 1 : min(mixedSweep / RingFace.tip, 1)
            )
        }

        func undrawn(scale: CGFloat) -> Ring {
            Ring(radius: radius * scale, stroke: stroke * scale, sweep: 0, opacity: 0)
        }
    }

    var calories: Ring
    var protein: Ring
    var fat: Ring
    var carbs: Ring
    var markShare: Double = 0

    static func settled(at progress: Double) -> Double {
        min(max(progress / settledProgress, 0), 1)
    }

    func grown(fromMark mark: LaunchRingGeometry, progress: Double) -> RingFace {
        guard progress < 1 else { return self }
        let scale = mark.scaledRadius / calories.radius
        let markRing = Ring(radius: mark.scaledRadius, stroke: mark.scaledStroke, sweep: mark.sweep)
        return RingFace(
            calories: markRing.mixed(with: calories, by: progress),
            protein: protein.undrawn(scale: scale).mixed(with: protein, by: progress),
            fat: fat.undrawn(scale: scale).mixed(with: fat, by: progress),
            carbs: carbs.undrawn(scale: scale).mixed(with: carbs, by: progress),
            markShare: 1 - progress
        )
    }

    static func mark(_ mark: LaunchRingGeometry) -> RingFace {
        let hidden = Ring(radius: 0, stroke: 0, sweep: 0, opacity: 0)
        return RingFace(
            calories: Ring(radius: mark.scaledRadius, stroke: mark.scaledStroke, sweep: mark.sweep),
            protein: hidden,
            fat: hidden,
            carbs: hidden,
            markShare: 1
        )
    }
}

struct RingFigure: View {

    let face: RingFace

    var body: some View {
        ZStack {
            pair(face.protein, track: AppColor.ringTintProtein, fill: AppColor.accentProtein)
            pair(face.fat, track: AppColor.ringTintFat, fill: AppColor.accentFat)
            pair(face.carbs, track: AppColor.ringTintCarbs, fill: AppColor.accentCarbs)
            pair(
                face.calories,
                track: AppColor.ringTintCalories,
                fill: AppColor.accentCalories,
                markShare: face.markShare
            )
        }
    }

    private func pair(_ ring: RingFace.Ring, track: Color, fill: Color, markShare: Double = 0) -> some View {
        RingPair(ring: ring, track: track, fill: fill, markShare: markShare)
    }
}

struct RingPair: View {

    let ring: RingFace.Ring
    let track: Color
    let fill: Color
    var markShare: Double = 0

    var body: some View {
        ZStack {
            trackLine(color: track)
                .opacity(1 - markShare)
            arc(color: fill)
        }
        .overlay {
            if markShare > 0 { markColors }
        }
        .opacity(ring.opacity)
    }

    private var markColors: some View {
        ZStack {
            trackLine(color: AppColor.Launch.track)
            arc(color: AppColor.Launch.ringArc)
            endDot
        }
        .opacity(markShare)
    }

    private var endDot: some View {
        let angle = Angle.degrees(ring.startDegrees + 360 * ring.sweep)
        let diameter = LaunchRingGeometry.mark.dotRadius * 2
        return Circle()
            .fill(AppColor.Launch.endDot)
            .frame(width: diameter, height: diameter)
            .offset(x: ring.radius * cos(angle.radians), y: ring.radius * sin(angle.radians))
    }

    private func trackLine(color: Color) -> some View {
        ArcShape(radius: ring.radius, sweepFraction: 1, startDegrees: ring.startDegrees)
            .stroke(color, style: StrokeStyle(lineWidth: ring.stroke, lineCap: .butt))
    }

    private func arc(color: Color) -> some View {
        ArcShape(radius: ring.radius, sweepFraction: ring.sweep, startDegrees: ring.startDegrees)
            .stroke(color, style: StrokeStyle(lineWidth: ring.stroke * ring.arcThickness, lineCap: .round))
    }
}

private struct ArcShape: Shape {

    var radius: CGFloat
    var sweepFraction: Double
    let startDegrees: Double

    var animatableData: AnimatablePair<CGFloat, Double> {
        get { AnimatablePair(radius, sweepFraction) }
        set {
            radius = newValue.first
            sweepFraction = newValue.second
        }
    }

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let safeFraction = max(0, min(sweepFraction, 1))
        guard safeFraction > 0 else { return path }
        path.addArc(
            center: CGPoint(x: rect.midX, y: rect.midY),
            radius: radius,
            startAngle: .degrees(startDegrees),
            endAngle: .degrees(startDegrees + 360 * safeFraction),
            clockwise: false
        )
        return path
    }
}
