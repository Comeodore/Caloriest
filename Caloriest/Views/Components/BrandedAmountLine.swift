import SwiftUI

struct BrandedAmountLine: View {

    let brand: String?
    let amount: String

    var body: some View {
        content
            .font(AppFont.caption1.monospacedDigit())
            .foregroundStyle(AppColor.textSecondary)
    }

    @ViewBuilder
    private var content: some View {
        if let brand = brand?.trimmedNonEmpty {
            HStack(spacing: 0) {
                Text(brand)
                    .truncationMode(.tail)
                Text(verbatim: " · \(amount)")
                    .layoutPriority(1)
            }
            .lineLimit(1)
        } else {
            Text(amount)
                .lineLimit(1)
        }
    }
}
