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

    var face: RingFace {
        RingFace(
            calories: RingFace.Ring(
                radius: ringSpec.kcalRadius,
                stroke: ringSpec.kcalStroke,
                sweep: balances.kcal.fillFraction
            ),
            protein: macroRing(radius: ringSpec.proteinRadius, balance: balances.protein),
            fat: macroRing(radius: ringSpec.fatRadius, balance: balances.fat),
            carbs: macroRing(radius: ringSpec.carbsRadius, balance: balances.carbs)
        )
    }

    var body: some View {
        RingFigure(face: face)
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

    private func macroRing(radius: CGFloat, balance: DayBalance) -> RingFace.Ring {
        RingFace.Ring(
            radius: radius,
            stroke: ringSpec.macroStroke,
            sweep: balance.fillFraction,
            opacity: expanded ? 1 : 0
        )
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
