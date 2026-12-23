import SwiftUI

struct HeroCard: View {

    let totals: CachedMacros
    let macroTotals: DailyMacroTotals
    let goalKcal: Int
    let goalMacros: MacroGrams
    let goalPending: Bool

    @AppStorage("heroDetailsExpanded") private var expanded: Bool = false

    private var balance: DayBalance {
        DayBalance(eaten: totals.kcal, goal: Double(goalKcal))
    }

    private var goalMacroBundle: CachedMacros {
        guard !goalPending else { return .zero }
        return CachedMacros(
            kcal: Double(goalKcal),
            p: goalMacros.protein,
            f: goalMacros.fat,
            c: goalMacros.carbs
        )
    }

    var body: some View {
        CaloriesCardSurface(padding: 20) {
            ZStack(alignment: .topTrailing) {
                VStack(alignment: .leading, spacing: 0) {
                    ringAndMetricRow
                    macroSection
                        .sectionCollapse(collapsed: !expanded, duration: AppMotion.Duration.heroDetailsHeight)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                detailsToggle
            }
        }
        .padding(.horizontal, 16)
    }

    private var detailsToggle: some View {
        Button {
            handleDetailsToggle()
        } label: {
            HStack(spacing: 4) {
                Text("Details")
                    .font(AppFont.inlineBadge)
                    .kerning(-0.08)
                    .foregroundStyle(AppColor.textSecondary)
                Image(systemName: "chevron.down")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(AppColor.textSecondary)
                    .rotationEffect(.degrees(expanded ? 180 : 0))
                    .animation(
                        AppMotion.ease(duration: AppMotion.Duration.chevronRotate),
                        value: expanded
                    )
            }
            .padding(.leading, 12)
            .padding(.trailing, 10)
            .padding(.vertical, 6)
            .background(
                Capsule()
                    .fill(expanded ? AppColor.bgTintStrong : AppColor.bgTint)
                    .animation(AppMotion.ease, value: expanded)
            )
            .contentShape(Capsule().inset(by: -8))
        }
        .buttonStyle(.plain)
    }

    private var ringAndMetricRow: some View {
        HStack(alignment: .center, spacing: 18) {
            MorphingRing(
                totals: totals,
                goal: goalMacroBundle,
                expanded: expanded,
                size: 128
            )
            .redacted(reason: goalPending ? .placeholder : [])
            .animation(AppMotion.ease(duration: AppMotion.Duration.backdropFade), value: goalPending)
            metricColumn
        }
    }

    private var metricColumn: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Remaining")
                .font(AppFont.chipLabel)
                .foregroundStyle(AppColor.textSecondary)
            KcalValueLabel(
                value: KcalFormat.plain(balance.remaining),
                spacing: 6,
                unitFont: .system(size: 16, weight: .medium),
                unitKerning: -0.43,
                valueTransition: AnyView(
                    AnimatedNumber(
                        value: balance.remaining,
                        font: AppFont.heroRemaining,
                        color: AppColor.textPrimary,
                        kerning: -0.6
                    ) { KcalFormat.plain($0) }
                        .lineLimit(1)
                )
            )
            .redacted(reason: goalPending ? .placeholder : [])
            .padding(.top, 4)
            eatenOfGoalLine
                .padding(.top, 6)
        }
        .animation(AppMotion.ease(duration: AppMotion.Duration.backdropFade), value: goalPending)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var eatenOfGoalLine: some View {
        Color.clear
            .modifier(
                CountingNumber(
                    value: totals.kcal,
                    format: eatenOfGoal,
                    font: AppFont.footnote,
                    color: AppColor.textSecondary,
                    kerning: 0
                )
            )
            .fixedSize(horizontal: false, vertical: true)
            .animation(AppMotion.countTween, value: totals.kcal)
            .redacted(reason: goalPending ? .placeholder : [])
    }

    private func eatenOfGoal(_ eaten: Double) -> String {
        String(localized: "Eaten \(KcalFormat.plain(eaten)) of \(KcalFormat.plain(goalKcal))")
    }

    private var macroSection: some View {
        VStack(alignment: .leading, spacing: 0) {
            HairlineSeparator()
                .padding(.top, 16)
            HStack(alignment: .top, spacing: 12) {
                MacroDetail(
                    label: String(localized: "Protein"),
                    color: AppColor.accentProtein,
                    consumed: macroTotals.consumedProtein,
                    goalGrams: goalMacros.protein,
                    goalPending: goalPending
                )
                .frame(maxWidth: .infinity, alignment: .leading)
                MacroDetail(
                    label: String(localized: "Fat"),
                    color: AppColor.accentFat,
                    consumed: macroTotals.consumedFat,
                    goalGrams: goalMacros.fat,
                    goalPending: goalPending
                )
                .frame(maxWidth: .infinity, alignment: .leading)
                MacroDetail(
                    label: String(localized: "Carbs"),
                    color: AppColor.accentCarbs,
                    consumed: macroTotals.consumedCarbs,
                    goalGrams: goalMacros.carbs,
                    goalPending: goalPending
                )
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.top, 14)
        }
    }

    private func handleDetailsToggle() {
        expanded.toggle()
    }
}
