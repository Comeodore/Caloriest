import SwiftUI

struct AmountNutritionCard: View {

    let macros: CachedMacros

    var body: some View {
        CaloriesCardSurface(padding: 16) {
            VStack(spacing: 14) {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text("Calories")
                        .font(AppFont.subhead)
                        .foregroundStyle(AppColor.textPrimary)
                    Spacer(minLength: 0)
                    Text(KcalFormat.plain(macros.kcal))
                        .font(AppFont.mealKcal)
                        .foregroundStyle(AppColor.textPrimary)
                        .contentTransition(.numericText(value: Double(KcalFormat.rounded(macros.kcal))))
                        .animation(
                            AppMotion.ease(duration: AppMotion.Duration.segmentedThumb),
                            value: KcalFormat.rounded(macros.kcal)
                        )
                    Text("kcal")
                        .font(AppFont.kcalUnitSmall)
                        .foregroundStyle(AppColor.textTertiary)
                }
                HairlineSeparator()
                MacroColumns(macros: macros)
            }
        }
    }
}

struct MacroColumns: View {

    let macros: CachedMacros

    var body: some View {
        HStack(alignment: .top, spacing: 0) {
            cell(tint: AppColor.accentProtein, label: "Protein", grams: macros.p)
            cell(tint: AppColor.accentFat, label: "Fat", grams: macros.f)
            cell(tint: AppColor.accentCarbs, label: "Carbs", grams: macros.c)
        }
    }

    private func cell(tint: Color, label: LocalizedStringKey, grams: Double) -> some View {
        VStack(spacing: 4) {
            title(tint: tint, label: label)
            styledValue(grams)
        }
        .frame(maxWidth: .infinity)
    }

    private func title(tint: Color, label: LocalizedStringKey) -> some View {
        HStack(spacing: 6) {
            Circle()
                .fill(tint)
                .frame(width: 8, height: 8)
            Text(label)
                .font(AppFont.footnote)
                .foregroundStyle(AppColor.textSecondary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
    }

    private func styledValue(_ grams: Double) -> some View {
        value(grams)
            .font(.system(size: 15, weight: .semibold, design: .rounded).monospacedDigit())
            .foregroundStyle(AppColor.textPrimary)
    }

    @ViewBuilder
    private func value(_ grams: Double) -> some View {
        if macros.areMacrosUnknown {
            Text(verbatim: "—")
        } else {
            Text(Quantity.wholeGrams(grams))
                .contentTransition(.numericText(value: Double(MacroFormat.grams(grams))))
                .animation(AppMotion.ease(duration: AppMotion.Duration.segmentedThumb), value: MacroFormat.grams(grams))
        }
    }
}
