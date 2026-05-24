import SwiftUI

struct MealRow: View {

    let entry: DiaryEntry

    var body: some View {
        HStack(alignment: .center, spacing: 10) {
            FoodThumb(foodId: entry.foodId, name: entry.name)
            VStack(alignment: .leading, spacing: 1) {
                Text(entry.name ?? "Untitled food")
                    .font(.system(size: 15, weight: .semibold, design: .default))
                    .kerning(-0.24)
                    .foregroundStyle(AppColor.textPrimary)
                    .lineLimit(1)
                    .truncationMode(.tail)
                Text(macroSubtitle)
                    .font(.system(size: 12, weight: .regular, design: .default).monospacedDigit())
                    .foregroundStyle(AppColor.textSecondary)
                    .lineLimit(1)
                    .truncationMode(.tail)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            kcalTrailing
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
    }

    private var macroSubtitle: String {
        let macros = entry.cachedMacros
        let proteinPart = "\(Int(macros.p.rounded()))P"
        let fatPart = "\(Int(macros.f.rounded()))F"
        let carbsPart = "\(Int(macros.c.rounded()))C"
        return "\(proteinPart) · \(fatPart) · \(carbsPart)"
    }

    private var kcalTrailing: some View {
        HStack(alignment: .firstTextBaseline, spacing: 2) {
            Text(kcalValueText)
                .font(.system(size: 16, weight: .bold, design: .rounded).monospacedDigit())
                .kerning(-0.4)
                .foregroundStyle(AppColor.textPrimary)
            Text("kcal")
                .font(.system(size: 10, weight: .medium, design: .default))
                .foregroundStyle(AppColor.textSecondary)
        }
    }

    private var kcalValueText: String {
        String(Int(entry.cachedMacros.kcal.rounded()))
    }
}
