import SwiftUI

struct IngredientRowTitle: View {

    let name: String
    let brand: String?
    let amount: String

    var body: some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(name)
                .font(AppFont.rowTitle)
                .kerning(-0.24)
                .foregroundStyle(AppColor.textPrimary)
                .lineLimit(2)
                .multilineTextAlignment(.leading)
            BrandedAmountLine(brand: brand, amount: amount)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
