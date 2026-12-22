import SwiftUI

struct RecipeNutritionCard: View {

    let dish: Dish

    var body: some View {
        GlassSurface(radius: Radius.recipeListCard, padding: 0) {
            Grid(alignment: .trailing, horizontalSpacing: 14, verticalSpacing: 11) {
                header
                ForEach(dish.nutritionRows) { row in
                    GridRow {
                        Text(row.title)
                            .font(AppFont.subhead)
                            .foregroundStyle(AppColor.textSecondary)
                            .lineLimit(2)
                            .minimumScaleFactor(0.8)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .gridColumnAlignment(.leading)
                        value(row.whole)
                        if showsPer100 {
                            value(row.per100 ?? "")
                        }
                    }
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 14)
        }
    }

    private var showsPer100: Bool {
        !RecipeMath.isFixed(cookedWeightG: dish.cookedWeightG)
    }

    private var header: some View {
        GridRow {
            Color.clear
                .gridCellUnsizedAxes([.horizontal, .vertical])
            columnTitle(String(localized: "Whole recipe"))
            if showsPer100 {
                columnTitle(Quantity.amount(100, isLiquid: dish.isLiquid))
            }
        }
    }

    private func columnTitle(_ text: String) -> some View {
        Text(text)
            .font(AppFont.caption1)
            .foregroundStyle(AppColor.textTertiary)
            .multilineTextAlignment(.trailing)
    }

    private func value(_ text: String) -> some View {
        Text(text)
            .font(AppFont.rowTitle.monospacedDigit())
            .foregroundStyle(AppColor.textPrimary)
            .lineLimit(1)
            .minimumScaleFactor(0.7)
    }
}
