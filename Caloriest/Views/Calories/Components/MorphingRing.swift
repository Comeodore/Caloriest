import SwiftUI

struct MorphingRing: View {

    let totals: CachedMacros
    let goal: CachedMacros
    let expanded: Bool
    var size: CGFloat = 128

    private static let kcalExtraStartDegrees: Double = 3

    private var ringSpec: RingSpec {
        RingSpec(size: size, expanded: expanded)
    }

    private var fillFractions: FillFractions {
        FillFractions(totals: totals, goal: goal)
    }

    var body: some View {
        ZStack {
            ringPair(
                radius: ringSpec.kcalRadius,
                stroke: ringSpec.kcalStroke,
                trackColor: AppColor.ringTintCalories,
                fillColor: AppColor.accentCalories,
                fillFraction: fillFractions.kcal,
                opacity: 1.0,
                startOffsetDegrees: expanded ? 0 : Self.kcalExtraStartDegrees
            )
            ringPair(
                radius: ringSpec.proteinRadius,
                stroke: ringSpec.macroStroke,
                trackColor: AppColor.ringTintProtein,
                fillColor: AppColor.accentProtein,
                fillFraction: fillFractions.protein,
                opacity: expanded ? 1.0 : 0.0
            )
            ringPair(
                radius: ringSpec.fatRadius,
                stroke: ringSpec.macroStroke,
                trackColor: AppColor.ringTintFat,
                fillColor: AppColor.accentFat,
                fillFraction: fillFractions.fat,
                opacity: expanded ? 1.0 : 0.0
            )
            ringPair(
                radius: ringSpec.carbsRadius,
                stroke: ringSpec.macroStroke,
                trackColor: AppColor.ringTintCarbs,
                fillColor: AppColor.accentCarbs,
                fillFraction: fillFractions.carbs,
                opacity: expanded ? 1.0 : 0.0
            )
        }
        .frame(width: size, height: size)
        .animation(
            AppMotion.ease(duration: AppMotion.Duration.ringRadius),
            value: ringSpec
        )
        .animation(
            AppMotion.ease(duration: AppMotion.Duration.ringDashoffset),
            value: fillFractions
        )
        .animation(
            .easeInOut(duration: AppMotion.Duration.chevronRotate),
            value: expanded
        )
    }

    private func ringPair(
        radius: CGFloat,
        stroke: CGFloat,
        trackColor: Color,
        fillColor: Color,
        fillFraction: Double,
        opacity: Double,
        startOffsetDegrees: Double = 0
    ) -> some View {
        ZStack {
            ArcShape(radius: radius, sweepFraction: 1.0, startOffsetDegrees: startOffsetDegrees)
                .stroke(
                    trackColor,
                    style: StrokeStyle(lineWidth: stroke, lineCap: .butt)
                )
            ArcShape(radius: radius, sweepFraction: fillFraction, startOffsetDegrees: startOffsetDegrees)
                .stroke(
                    fillColor,
                    style: StrokeStyle(lineWidth: stroke, lineCap: .round)
                )
        }
        .opacity(opacity)
    }
}

private struct RingSpec: Equatable {

    static let expandedStroke: CGFloat = 8
    static let collapsedStroke: CGFloat = 22
    static let interRingGap: CGFloat = 3
    static let outerMargin: CGFloat = 2

    let size: CGFloat
    let expanded: Bool

    var kcalStroke: CGFloat {
        expanded ? Self.expandedStroke : Self.collapsedStroke
    }

    var macroStroke: CGFloat {
        expanded ? Self.expandedStroke : 0
    }

    var kcalRadius: CGFloat {
        let stroke = kcalStroke
        return size / 2 - stroke / 2 - Self.outerMargin
    }

    var proteinRadius: CGFloat {
        if expanded {
            return kcalRadius - Self.expandedStroke - Self.interRingGap
        }
        let collapsedOuter = size / 2 - Self.collapsedStroke / 2 - Self.outerMargin
        return collapsedOuter * 0.62
    }

    var fatRadius: CGFloat {
        if expanded {
            return proteinRadius - Self.expandedStroke - Self.interRingGap
        }
        let collapsedOuter = size / 2 - Self.collapsedStroke / 2 - Self.outerMargin
        return collapsedOuter * 0.42
    }

    var carbsRadius: CGFloat {
        if expanded {
            return fatRadius - Self.expandedStroke - Self.interRingGap
        }
        let collapsedOuter = size / 2 - Self.collapsedStroke / 2 - Self.outerMargin
        return collapsedOuter * 0.22
    }
}

private struct FillFractions: Equatable {

    let kcal: Double
    let protein: Double
    let fat: Double
    let carbs: Double

    init(totals: CachedMacros, goal: CachedMacros) {
        kcal = Self.clampedFraction(consumed: totals.kcal, goal: goal.kcal)
        protein = Self.clampedFraction(consumed: totals.p, goal: goal.p)
        fat = Self.clampedFraction(consumed: totals.f, goal: goal.f)
        carbs = Self.clampedFraction(consumed: totals.c, goal: goal.c)
    }

    private static func clampedFraction(consumed: Double, goal: Double) -> Double {
        guard goal > 0 else { return 0 }
        return min(max(consumed / goal, 0), 1)
    }
}

private struct ArcShape: Shape {

    var radius: CGFloat
    var sweepFraction: Double
    var startOffsetDegrees: Double = 0

    var animatableData: AnimatablePair<CGFloat, Double> {
        get { AnimatablePair(radius, sweepFraction) }
        set {
            radius = newValue.first
            sweepFraction = newValue.second
        }
    }

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let center = CGPoint(x: rect.midX, y: rect.midY)
        let safeFraction = max(0, min(sweepFraction, 1))
        guard safeFraction > 0 else { return path }
        let base = -90 + LaunchRingGeometry.nudgeDegrees + startOffsetDegrees
        let startAngle = Angle.degrees(base)
        let endAngle = Angle.degrees(base + 360 * safeFraction)
        path.addArc(
            center: center,
            radius: radius,
            startAngle: startAngle,
            endAngle: endAngle,
            clockwise: false
        )
        return path
    }
}
