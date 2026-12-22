import SwiftUI

struct IngredientRowTitle: View {

    let name: String
    let brand: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(name)
                .font(.system(size: 15, weight: .medium))
                .kerning(-0.24)
                .foregroundStyle(AppColor.textPrimary)
                .lineLimit(2)
            if let brand = brand?.trimmedNonEmpty {
                Text(brand)
                    .font(.system(size: 11.5))
                    .kerning(-0.05)
                    .foregroundStyle(AppColor.textTertiary)
                    .lineLimit(1)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
