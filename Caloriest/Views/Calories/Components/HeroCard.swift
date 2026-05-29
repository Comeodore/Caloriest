import OSLog
import SwiftUI

struct HeroCard: View {

    private static let logger = Logger(subsystem: "com.caloriest.app", category: "Diary")

    let totals: CachedMacros
    let macroTotals: DailyMacroTotals
    let goalKcal: Int
    let goalMacros: MacroGrams

    @State private var expanded: Bool = false
    @State private var macroSectionMeasuredHeight: CGFloat = 0

    private var remainingKcal: Int {
        max(0, goalKcal - Int(totals.kcal.rounded()))
    }

    private var goalMacroBundle: CachedMacros {
        CachedMacros(
            kcal: Double(goalKcal),
            p: goalMacros.protein,
            f: goalMacros.fat,
            c: goalMacros.carbs
        )
    }

    private var consumedKcalText: String {
        formattedInteger(Int(totals.kcal.rounded()))
    }

    private var goalKcalText: String {
        formattedInteger(goalKcal)
    }

    private var remainingKcalText: String {
        formattedInteger(remainingKcal)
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
        }
    }

    private var detailsToggle: some View {
        Button {
            handleDetailsToggle()
        } label: {
            HStack(spacing: 4) {
                Text("Details")
                    .font(.system(size: 12, weight: .semibold, design: .default))
                    .kerning(-0.08)
                    .foregroundStyle(AppColor.textSecondary)
                ChevronDownIcon(size: 12, color: AppColor.textSecondary)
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
            metricColumn
        }
    }

    private var metricColumn: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("REMAINING")
                .font(.system(size: 13, weight: .medium, design: .default))
                .kerning(0.4)
                .foregroundStyle(AppColor.textSecondary)
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(remainingKcalText)
                    .font(AppFont.heroRemaining)
                    .kerning(-0.6)
                    .foregroundStyle(AppColor.textPrimary)
                    .contentTransition(.numericText())
                    .lineLimit(1)
                Text("kcal")
                    .font(.system(size: 16, weight: .medium, design: .default))
                    .kerning(-0.43)
                    .foregroundStyle(AppColor.textSecondary)
            }
            .padding(.top, 4)
            Text("\(consumedKcalText) eaten of \(goalKcalText) goal")
                .font(.system(size: 13, weight: .regular, design: .default).monospacedDigit())
                .foregroundStyle(AppColor.textSecondary)
                .padding(.top, 6)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .animation(AppMotion.ease(duration: AppMotion.Duration.ringDashoffset), value: remainingKcal)
    }

    private var macroDisclosure: some View {
        ZStack(alignment: .top) {
            macroSection
                .fixedSize(horizontal: false, vertical: true)
                .background(macroSectionHeightProbe)
                .hidden()
                .accessibilityHidden(true)
            macroSection
                .opacity(expanded ? 1 : 0)
                .offset(y: expanded ? 0 : -4)
                .accessibilityHidden(!expanded)
        }
        .frame(
            height: expanded ? macroSectionMeasuredHeight : 0,
            alignment: .top
        )
        .frame(maxWidth: .infinity)
        .clipped()
        .animation(
            AppMotion.ease(duration: AppMotion.Duration.disclosureGrid),
            value: expanded
        )
    }

    private var macroSection: some View {
        VStack(alignment: .leading, spacing: 0) {
            Rectangle()
                .fill(AppColor.separator)
                .frame(height: 0.5)
                .padding(.top, 16)
            HStack(alignment: .top, spacing: 12) {
                MacroDetail(
                    label: "Protein",
                    color: AppColor.accentProtein,
                    consumed: macroTotals.consumedProtein,
                    goalGrams: goalMacros.protein
                )
                .frame(maxWidth: .infinity, alignment: .leading)
                MacroDetail(
                    label: "Fat",
                    color: AppColor.accentFat,
                    consumed: macroTotals.consumedFat,
                    goalGrams: goalMacros.fat
                )
                .frame(maxWidth: .infinity, alignment: .leading)
                MacroDetail(
                    label: "Carbs",
                    color: AppColor.accentCarbs,
                    consumed: macroTotals.consumedCarbs,
                    goalGrams: goalMacros.carbs
                )
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.top, 14)
        }
    }

    private var macroSectionHeightProbe: some View {
        GeometryReader { proxy in
            Color.clear
                .preference(key: HeroCardMacroHeightKey.self, value: proxy.size.height)
        }
        .onPreferenceChange(HeroCardMacroHeightKey.self) { value in
            Task { @MainActor in
                if value > 0, abs(macroSectionMeasuredHeight - value) > 0.5 {
                    macroSectionMeasuredHeight = value
                }
            }
        }
    }

    private func handleDetailsToggle() {
        let willExpand = !expanded
        Self.logger.info("[Diary] HeroCard.detailsTap willExpand=\(willExpand, privacy: .public)")
        withAnimation(AppMotion.ease(duration: AppMotion.Duration.disclosureGrid)) {
            expanded.toggle()
        }
    }

    private func formattedInteger(_ value: Int) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.groupingSeparator = ","
        formatter.usesGroupingSeparator = true
        return formatter.string(from: NSNumber(value: value)) ?? "\(value)"
    }
}

private struct HeroCardMacroHeightKey: PreferenceKey {

    static let defaultValue: CGFloat = 0

    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = max(value, nextValue())
    }
}
