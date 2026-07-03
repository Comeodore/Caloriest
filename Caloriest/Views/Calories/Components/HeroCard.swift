import OSLog
import SwiftUI

struct HeroCard: View {

    private static let logger: Logger = .caloriest(.diary)

    let totals: CachedMacros
    let macroTotals: DailyMacroTotals
    let goalKcal: Int
    let goalMacros: MacroGrams
    let goalPending: Bool

    @AppStorage("heroDetailsExpanded") private var expanded: Bool = false
    @State private var renderExpanded: Bool = false
    @State private var macroSectionMeasuredHeight: CGFloat = 0

    private var remainingKcal: Int {
        max(0, goalKcal - Int(totals.kcal.rounded()))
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

    private var goalKcalText: String {
        KcalFormat.plain(goalKcal)
    }

    private var remainingKcalText: String {
        KcalFormat.plain(remainingKcal)
    }

    var body: some View {
        CaloriesCardSurface(padding: 20) {
            ZStack(alignment: .topTrailing) {
                VStack(alignment: .leading, spacing: 0) {
                    ringAndMetricRow
                    macroDisclosure
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                detailsToggle
            }
        }
        .padding(.horizontal, 16)
        .onAppear {
            Self.logger.info("[Diary] HeroCard.appear expanded=\(expanded, privacy: .public)")
            renderExpanded = expanded
        }
        .onChange(of: expanded) { _, newValue in
            Self.logger.info("[Diary] HeroCard.detailsHeightToggle expanded=\(newValue, privacy: .public)")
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
            .padding(.vertical, 6)
            .background(
                Capsule()
                    .fill(expanded ? AppColor.bgTintStrong : AppColor.bgTint)
                    .animation(.easeInOut(duration: 0.2), value: expanded)
            )
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(expanded ? "Hide details" : "Show details")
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
            Text("REMAINING")
                .font(AppFont.chipLabel)
                .kerning(0.4)
                .foregroundStyle(AppColor.textSecondary)
            KcalValueLabel(
                value: remainingKcalText,
                spacing: 6,
                unitFont: .system(size: 16, weight: .medium, design: .default),
                unitKerning: -0.43,
                valueTransition: AnyView(
                    AnimatedNumber(
                        value: Double(remainingKcal),
                        font: AppFont.heroRemaining,
                        color: AppColor.textPrimary,
                        kerning: -0.6
                    ) { KcalFormat.plain(Int($0.rounded())) }
                        .lineLimit(1)
                )
            )
            .redacted(reason: goalPending ? .placeholder : [])
            .animation(AppMotion.ease(duration: AppMotion.Duration.backdropFade), value: goalPending)
            .padding(.top, 4)
            eatenOfGoalLine
                .padding(.top, 6)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var eatenOfGoalLine: some View {
        HStack(spacing: 0) {
            AnimatedNumber(
                value: totals.kcal,
                font: .system(size: 13, weight: .regular, design: .default),
                color: AppColor.textSecondary
            ) { KcalFormat.plain(Int($0.rounded())) }
            Text(" eaten of ")
                .font(.system(size: 13, weight: .regular, design: .default).monospacedDigit())
                .foregroundStyle(AppColor.textSecondary)
            Text("\(goalKcalText) goal")
                .font(.system(size: 13, weight: .regular, design: .default).monospacedDigit())
                .foregroundStyle(AppColor.textSecondary)
                .redacted(reason: goalPending ? .placeholder : [])
                .animation(AppMotion.ease(duration: AppMotion.Duration.backdropFade), value: goalPending)
        }
        .lineLimit(1)
    }

    private var macroDisclosure: some View {
        ZStack(alignment: .top) {
            macroSection
                .fixedSize(horizontal: false, vertical: true)
                .measuredHeight($macroSectionMeasuredHeight)
                .hidden()
                .accessibilityHidden(true)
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
                .accessibilityHidden(!expanded)
        }
        .frame(height: macroSectionHeight, alignment: .top)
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
                    label: "Protein",
                    color: AppColor.accentProtein,
                    consumed: macroTotals.consumedProtein,
                    goalGrams: goalMacros.protein,
                    goalPending: goalPending
                )
                .frame(maxWidth: .infinity, alignment: .leading)
                MacroDetail(
                    label: "Fat",
                    color: AppColor.accentFat,
                    consumed: macroTotals.consumedFat,
                    goalGrams: goalMacros.fat,
                    goalPending: goalPending
                )
                .frame(maxWidth: .infinity, alignment: .leading)
                MacroDetail(
                    label: "Carbs",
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
        let willExpand = !expanded
        Self.logger.info("[Diary] HeroCard.detailsTap willExpand=\(willExpand, privacy: .public)")
        expanded.toggle()
    }
}
