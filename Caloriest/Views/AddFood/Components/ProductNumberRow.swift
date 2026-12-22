import SwiftUI

struct ProductNumberRow: View {

    private static var fieldWidth: CGFloat {
        let widest = ("88888.8" as NSString).size(withAttributes: [.font: AppUIFont.amountField]).width
        return ceil(widest) + 2
    }

    let tint: Color?
    let label: LocalizedStringKey
    @Binding var text: String
    @Binding var isFocused: Bool
    let unit: LocalizedStringKey
    let placeholder: String

    var body: some View {
        HStack(spacing: 12) {
            if let tint {
                Circle()
                    .fill(tint)
                    .frame(width: 8, height: 8)
            }
            Text(label)
                .font(AppFont.subhead)
                .kerning(-0.24)
                .foregroundStyle(AppColor.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .frame(maxWidth: .infinity, alignment: .leading)
            NumericTextField(
                text: $text,
                isFocused: $isFocused,
                maxIntDigits: 5,
                precision: 1,
                font: AppUIFont.amountField,
                textColor: UIColor(AppColor.textPrimary),
                tintColor: UIColor(AppColor.accentSystem),
                width: Self.fieldWidth + 16,
                placeholder: placeholder,
                contentInsets: UIEdgeInsets(top: 8, left: 8, bottom: 8, right: 8),
                selectsTextOnFocus: true,
                onChange: { _ in }
            )
            .frame(width: Self.fieldWidth + 16)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(AppColor.bgTint)
            )
            Text(unit)
                .font(AppFont.footnote)
                .foregroundStyle(AppColor.textSecondary)
                .frame(minWidth: 26, alignment: .leading)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .frame(minHeight: 52)
    }
}
