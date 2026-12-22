import SwiftUI
import UIKit

struct NumericChipField: View {

    @Binding var text: String
    var isFocused: Binding<Bool>?
    let maxIntDigits: Int
    var restingIntDigits: Int = 3
    let precision: Int
    let font: UIFont
    let unit: String
    let unitFont: UIFont
    var isInvalid: Bool = false
    var selectsTextOnFocus: Bool = false
    var placeholder: String = "0"
    var cornerRadius: CGFloat = Radius.recipeGramsChip
    var horizontalPadding: CGFloat = 8
    var verticalPadding: CGFloat = 3
    var unitSpacing: CGFloat = 5
    var valueColor: Color = AppColor.textPrimary
    var invalidColor: Color = AppColor.destructive
    var unitColor: Color = AppColor.textSecondary
    var focusRingColor: Color = AppColor.accentSystem
    var backgroundColor: Color = AppColor.bgTint
    var ringWidth: CGFloat = 1.5
    var ringAnimation: Animation = AppMotion.ease(duration: AppMotion.Duration.recipeFocusRing)
    var onChange: (String) -> Void = { _ in }
    var onCommit: (() -> Void)?

    var body: some View {
        HStack(alignment: .center, spacing: unitSpacing) {
            pill
            Text(unit)
                .font(Font(unitFont))
                .foregroundStyle(unitColor)
                .lineLimit(1)
                .frame(width: unitWidth, alignment: .leading)
                .allowsHitTesting(false)
        }
    }

    private var pill: some View {
        NumericTextField(
            text: $text,
            isFocused: isFocused,
            maxIntDigits: maxIntDigits,
            precision: precision,
            font: font,
            textColor: UIColor(isInvalid ? invalidColor : valueColor),
            tintColor: UIColor(focusRingColor),
            width: fieldWidth,
            alignment: .right,
            placeholder: placeholder,
            contentInsets: UIEdgeInsets(
                top: verticalPadding,
                left: horizontalPadding,
                bottom: verticalPadding,
                right: horizontalPadding
            ),
            selectsTextOnFocus: selectsTextOnFocus,
            onChange: onChange,
            onCommit: onCommit
        )
        .frame(width: fieldWidth)
        .background(
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .fill(backgroundColor)
        )
        .overlay(
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .strokeBorder(ringColor, lineWidth: ringWidth)
        )
        .contentShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
        .animation(ringAnimation, value: focused)
        .animation(ringAnimation, value: isInvalid)
    }

    private var focused: Bool {
        isFocused?.wrappedValue ?? false
    }

    private var ringColor: Color {
        if focused { return focusRingColor }
        if isInvalid { return invalidColor }
        return .clear
    }

    private var numberWidth: CGFloat {
        let measured = (digitTemplate as NSString)
            .size(withAttributes: [.font: font])
            .width
        return ceil(measured) + 2
    }

    private var unitWidth: CGFloat {
        let widest = [unit, MacroFormat.unitShort(isLiquid: true), MacroFormat.unitShort(isLiquid: false)]
            .map { ($0 as NSString).size(withAttributes: [.font: unitFont]).width }
            .max() ?? 0
        return ceil(widest)
    }

    private var fieldWidth: CGFloat {
        horizontalPadding * 2 + numberWidth
    }

    private var digitTemplate: String {
        let typedDigits = text.prefix { $0 != "." }.count
        let intPart = String(repeating: "8", count: min(maxIntDigits, max(restingIntDigits, typedDigits)))
        if precision <= 0 {
            return intPart
        }
        return intPart + "." + String(repeating: "8", count: precision)
    }
}
