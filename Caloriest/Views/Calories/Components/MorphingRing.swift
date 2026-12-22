import SwiftUI

struct MorphingRing: View {

    let totals: CachedMacros
    let goal: CachedMacros
    let expanded: Bool
    var size: CGFloat = 128

    private var ringSpec: RingSpec {
        RingSpec(size: size, expanded: expanded)
    }

    private var balances: Balances {
        Balances(
            kcal: DayBalance(eaten: totals.kcal, goal: goal.kcal),
            protein: DayBalance(eaten: totals.p, goal: goal.p),
            fat: DayBalance(eaten: totals.f, goal: goal.f),
            carbs: DayBalance(eaten: totals.c, goal: goal.c)
        )
    }

    var body: some View {
        ZStack {
            ringPair(
                radius: ringSpec.kcalRadius,
                stroke: ringSpec.kcalStroke,
                trackColor: AppColor.ringTintCalories,
                fillColor: AppColor.accentCalories,
                balance: balances.kcal,
                opacity: 1.0
            )
            ringPair(
                radius: ringSpec.proteinRadius,
                stroke: ringSpec.macroStroke,
                trackColor: AppColor.ringTintProtein,
                fillColor: AppColor.accentProtein,
                balance: balances.protein,
                opacity: expanded ? 1.0 : 0.0
            )
            ringPair(
                radius: ringSpec.fatRadius,
                stroke: ringSpec.macroStroke,
                trackColor: AppColor.ringTintFat,
                fillColor: AppColor.accentFat,
                balance: balances.fat,
                opacity: expanded ? 1.0 : 0.0
            )
            ringPair(
                radius: ringSpec.carbsRadius,
                stroke: ringSpec.macroStroke,
                trackColor: AppColor.ringTintCarbs,
                fillColor: AppColor.accentCarbs,
                balance: balances.carbs,
                opacity: expanded ? 1.0 : 0.0
            )
        }
        .frame(width: size, height: size)
        .animation(
            AppMotion.ease(duration: AppMotion.Duration.heroDetailsHeight),
            value: ringSpec
        )
        .animation(
            AppMotion.ease(duration: AppMotion.Duration.ringDashoffset),
            value: balances
        )
        .animation(
            AppMotion.ease(duration: AppMotion.Duration.heroDetailsHeight),
            value: expanded
        )
    }

    private func ringPair(
        radius: CGFloat,
        stroke: CGFloat,
        trackColor: Color,
        fillColor: Color,
        balance: DayBalance,
        opacity: Double
    ) -> some View {
        ZStack {
            ArcShape(radius: radius, sweepFraction: 1.0)
                .stroke(
                    trackColor,
                    style: StrokeStyle(lineWidth: stroke, lineCap: .butt)
                )
            ArcShape(radius: radius, sweepFraction: balance.fillFraction)
                .stroke(
                    fillColor,
                    style: StrokeStyle(lineWidth: stroke, lineCap: .round)
                )
            ArcShape(radius: radius, sweepFraction: balance.overflowFraction)
                .stroke(
                    AppColor.ringOverflow,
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
        size / 2 - Self.collapsedStroke / 2 - Self.outerMargin
    }

    var proteinRadius: CGFloat {
        if expanded {
            return kcalRadius - Self.expandedStroke - Self.interRingGap
        }
        return kcalRadius * 0.62
    }

    var fatRadius: CGFloat {
        if expanded {
            return proteinRadius - Self.expandedStroke - Self.interRingGap
        }
        return kcalRadius * 0.42
    }

    var carbsRadius: CGFloat {
        if expanded {
            return fatRadius - Self.expandedStroke - Self.interRingGap
        }
        return kcalRadius * 0.22
    }
}

private struct Balances: Equatable {

    let kcal: DayBalance
    let protein: DayBalance
    let fat: DayBalance
    let carbs: DayBalance
}

private struct ArcShape: Shape {

    var radius: CGFloat
    var sweepFraction: Double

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
        let base = -90 + LaunchRingGeometry.nudgeDegrees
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
