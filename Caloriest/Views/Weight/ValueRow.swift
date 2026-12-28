import SwiftUI

struct ValueRow: View {

    static let height: CGFloat = 52

    let title: String
    let change: Double?
    let value: String
    var opensPage: Bool = false

    var body: some View {
        HStack(spacing: 10) {
            Text(title)
                .font(AppFont.subhead)
                .foregroundStyle(AppColor.textPrimary)
            Spacer(minLength: 8)
            if let changeText {
                Text(changeText)
                    .font(AppFont.footnote)
                    .foregroundStyle(AppColor.textSecondary)
            }
            Text(value)
                .font(AppFont.kcalRowValue)
                .foregroundStyle(AppColor.textPrimary)
                .frame(minWidth: 76, alignment: .trailing)
            if opensPage {
                RowChevron()
            }
        }
        .monospacedDigit()
        .lineLimit(1)
        .padding(.horizontal, 16)
        .frame(maxWidth: .infinity, minHeight: Self.height)
        .contentShape(Rectangle())
    }

    private var changeText: String? {
        guard let change, Quantity.number(abs(change)) != Quantity.number(0) else { return nil }
        return (change > 0 ? "+" : "−") + Quantity.number(abs(change))
    }
}
