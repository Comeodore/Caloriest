import SwiftUI

struct HeroCard: View {

    static let headlineHeight: CGFloat = 28

    let totals: CachedMacros
    let macroTotals: DailyMacroTotals
    let goalKcal: Int
    let goalMacros: MacroGrams
    let goalPending: Bool

    @AppStorage("heroDetailsExpanded") private var expanded: Bool = false
    @State private var renderExpanded: Bool = false
    @State private var macroSectionMeasuredHeight: CGFloat = 0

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
            VStack(alignment: .leading, spacing: 0) {
                ringAndMetricRow
                macroDisclosure
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, 16)
        .onAppear {
            renderExpanded = expanded
        }
        .onChange(of: expanded) { _, newValue in
            withAnimation(AppMotion.ease(duration: AppMotion.Duration.heroDetailsHeight)) {
                renderExpanded = newValue
            }
        }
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
            .frame(height: Self.headlineHeight)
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
            HStack(spacing: 0) {
                Text(balance.isOver ? "Over target" : "Remaining")
                    .font(AppFont.chipLabel)
                    .foregroundStyle(AppColor.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .contentTransition(.opacity)
                    .animation(AppMotion.ease(duration: AppMotion.Duration.segmentedThumb), value: balance.isOver)
                Spacer(minLength: 8)
                detailsToggle
                    .fixedSize()
            }
            KcalValueLabel(
                value: KcalFormat.plain(balance.amount),
                spacing: 6,
                unitFont: .system(size: 16, weight: .medium),
                unitKerning: -0.43,
                valueTransition: AnyView(
                    AnimatedNumber(
                        value: balance.difference,
                        font: AppFont.heroRemaining,
                        color: AppColor.textPrimary,
                        kerning: -0.6
                    ) { KcalFormat.plain(abs($0)) }
                        .lineLimit(1)
                )
            )
            .redacted(reason: goalPending ? .placeholder : [])
            .padding(.top, 2)
            eatenOfGoalLine
                .padding(.top, 4)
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

    private var macroDisclosure: some View {
        ZStack(alignment: .top) {
            macroSection
                .fixedSize(horizontal: false, vertical: true)
                .measuredHeight($macroSectionMeasuredHeight)
                .hidden()
            macroSection
                .fixedSize(horizontal: false, vertical: true)
                .opacity(expanded ? 1 : 0)
                .animation(
                    AppMotion.ease(duration: AppMotion.Duration.heroDetailsOpacity)
                        .delay(AppMotion.Duration.heroDetailsOpacityDelay),
                    value: expanded
                )
                .offset(y: expanded ? 0 : -4)
                .animation(
                    AppMotion.ease(duration: AppMotion.Duration.heroDetailsTranslate)
                        .delay(AppMotion.Duration.heroDetailsTranslateDelay),
                    value: expanded
                )
        }
        .frame(height: macroSectionHeight, alignment: .top)
        .animation(AppMotion.ease(duration: AppMotion.Duration.heroDetailsHeight), value: macroSectionMeasuredHeight)
        .frame(maxWidth: .infinity, alignment: .top)
        .clipped()
    }

    private var macroSectionHeight: CGFloat? {
        guard macroSectionMeasuredHeight > 0 else { return renderExpanded ? nil : 0 }
        return renderExpanded ? macroSectionMeasuredHeight : 0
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
