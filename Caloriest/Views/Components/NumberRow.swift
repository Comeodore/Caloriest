import SwiftUI

struct NumberRow<Fields: View>: View {

    var tint: Color?
    let label: LocalizedStringKey
    let unit: LocalizedStringKey
    var onLabelTap: (() -> Void)?
    @ViewBuilder let fields: () -> Fields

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
                .contentShape(Rectangle().inset(by: -16))
                .gesture(TapGesture().onEnded { onLabelTap?() }, including: onLabelTap == nil ? .none : .all)
            fields()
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

struct NumberRowField: View {

    private static let inset: CGFloat = 8

    @Binding var text: String
    @Binding var isFocused: Bool
    let limit: NumericLimit
    let widest: NumericLimit
    let placeholder: String
    var isInvalid: Bool = false
    var onCommit: (() -> Void)?

    var body: some View {
        NumericTextField(
            text: $text,
            isFocused: $isFocused,
            limit: limit,
            font: AppUIFont.amountField,
            textColor: UIColor(isInvalid ? AppColor.destructive : AppColor.textPrimary),
            tintColor: UIColor(AppColor.accentSystem),
            width: width,
            placeholder: placeholder,
            contentInsets: UIEdgeInsets(top: Self.inset, left: Self.inset, bottom: Self.inset, right: Self.inset),
            selectsTextOnFocus: true,
            onChange: { _ in },
            onCommit: onCommit
        )
        .frame(width: width)
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill(AppColor.bgTint)
        )
    }

    private var width: CGFloat {
        AppUIFont.amountField.width(of: widest) + 2 * Self.inset
    }
}
