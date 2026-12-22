import SwiftUI
import UIKit

struct OnbNumericRow<Accessory: View>: View {

    let label: String
    let unit: String
    let minimum: Double
    let maximum: Double
    let step: Double
    let precision: Int
    let customHint: String?
    let hintIsError: Bool
    let hintAsSubtitle: Bool
    let accessory: Accessory
    @Binding var value: Double?
    @Binding var focused: Bool

    @State private var draft: String = ""
    @State private var isInvalid: Bool = false
    @State private var invalidPulseCount: Int = 0

    init(
        label: String,
        value: Binding<Double?>,
        focused: Binding<Bool>,
        unit: String,
        minimum: Double,
        maximum: Double,
        step: Double = 1,
        precision: Int = 0,
        hint: String? = nil,
        hintIsError: Bool = false,
        hintAsSubtitle: Bool = false,
        @ViewBuilder accessory: () -> Accessory
    ) {
        self.label = label
        self._value = value
        self._focused = focused
        self.unit = unit
        self.minimum = minimum
        self.maximum = maximum
        self.step = step
        self.precision = precision
        self.customHint = hint
        self.hintIsError = hintIsError
        self.hintAsSubtitle = hintAsSubtitle
        self.accessory = accessory()
    }
}

extension OnbNumericRow where Accessory == EmptyView {

    init(
        label: String,
        value: Binding<Double?>,
        focused: Binding<Bool>,
        unit: String,
        minimum: Double,
        maximum: Double,
        step: Double = 1,
        precision: Int = 0,
        hint: String? = nil,
        hintIsError: Bool = false,
        hintAsSubtitle: Bool = false
    ) {
        self.init(
            label: label,
            value: value,
            focused: focused,
            unit: unit,
            minimum: minimum,
            maximum: maximum,
            step: step,
            precision: precision,
            hint: hint,
            hintIsError: hintIsError,
            hintAsSubtitle: hintAsSubtitle
        ) {
            EmptyView()
        }
    }
}

extension OnbNumericRow {

    var body: some View {
        Group {
            if hintAsSubtitle {
                subtitleLayout
            } else {
                stackedLayout
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 14)
        .frame(minHeight: 60)
        .contentShape(Rectangle())
        .sensoryFeedback(.warning, trigger: invalidPulseCount)
        .onTapGesture { focused = true }
        .onAppear {
            draft = value.map { MacroFormat.decimal($0, precision: precision) } ?? ""
        }
        .onChange(of: value) { _, newValue in
            if !focused {
                draft = newValue.map { MacroFormat.decimal($0, precision: precision) } ?? ""
            }
        }
    }

    private var subtitleLayout: some View {
        HStack(alignment: .center, spacing: 14) {
            VStack(alignment: .leading, spacing: 4) {
                labelText
                hintTextView
            }

            Spacer(minLength: 0)

            chromedPill
        }
    }

    private var stackedLayout: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .center) {
                labelText

                Spacer(minLength: 0)

                chromedPill
            }

            HStack(alignment: .firstTextBaseline, spacing: 8) {
                hintTextView

                Spacer(minLength: 0)

                accessory
            }
        }
    }

    private var labelText: some View {
        Text(label)
            .font(AppFont.footnote)
            .fontWeight(.medium)
            .tracking(0.52)
            .textCase(.uppercase)
            .foregroundStyle(AppColor.Onb.textSec)
    }

    private var hintTextView: some View {
        Text(hintText)
            .font(.system(size: 11.5))
            .tracking(-0.05)
            .foregroundStyle(hintColor)
            .animation(AppMotion.ease(duration: AppMotion.Duration.segmentedThumb), value: isInvalid)
            .animation(AppMotion.ease(duration: AppMotion.Duration.segmentedThumb), value: hintIsError)
            .lineLimit(2)
    }

    private var chromedPill: some View {
        pill
            .background(
                RoundedRectangle(cornerRadius: Radius.input, style: .continuous)
                    .fill(backgroundFill)
            )
            .overlay(
                RoundedRectangle(cornerRadius: Radius.input, style: .continuous)
                    .strokeBorder(borderColor, lineWidth: 1)
            )
            .animation(AppMotion.ease(duration: AppMotion.Duration.segmentedThumb), value: isInvalid)
            .animation(AppMotion.ease(duration: AppMotion.Duration.segmentedThumb), value: hintIsError)
            .animation(AppMotion.ease(duration: AppMotion.Duration.segmentedThumb), value: focused)
    }

    private var backgroundFill: Color {
        if isInvalid || hintIsError {
            return AppColor.Onb.negative.opacity(0.14)
        }
        if focused {
            return AppColor.Onb.tint
        }
        return .clear
    }

    private var borderColor: Color {
        (isInvalid || hintIsError) ? AppColor.Onb.negative.opacity(0.55) : .clear
    }

    private var hintColor: Color {
        (isInvalid || hintIsError) ? AppColor.Onb.negative : AppColor.Onb.textTer
    }

    private var hintText: String {
        if let customHint { return customHint }
        return String(localized: "Enter \(Int(minimum))\u{2013}\(Int(maximum)) \(unit)")
    }

    private var focusBinding: Binding<Bool> {
        Binding(
            get: { focused },
            set: { focused = $0 }
        )
    }

    private var pill: some View {
        HStack(alignment: .lastTextBaseline, spacing: 6) {
            NumericTextField(
                text: $draft,
                isFocused: focusBinding,
                maxIntDigits: maxIntDigits,
                precision: precision,
                font: AppUIFont.numericInput,
                textColor: UIColor(AppColor.Onb.text),
                tintColor: UIColor(AppColor.Onb.accent),
                width: fieldWidth,
                placeholder: "\u{2014}",
                placeholderColor: UIColor(AppColor.Onb.textTer),
                kerning: -0.9,
                onChange: { evaluateValue($0) },
                onCommit: { commit() }
            )
            .frame(width: fieldWidth)

            ZStack(alignment: .leadingLastTextBaseline) {
                ForEach([String(localized: "cm"), String(localized: "kg")], id: \.self) { other in
                    Text(other).hidden()
                }
                Text(unit)
            }
            .font(AppFont.unitLabel)
            .tracking(-0.08)
            .foregroundStyle(AppColor.Onb.textSec)
            .fixedSize()
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 4)
    }

    private var limitDigits: Int {
        String(Int(maximum)).count
    }

    private var maxIntDigits: Int {
        limitDigits + 1
    }

    private var widthPlaceholder: String {
        let typedDigits = draft.prefix { $0 != "." }.count
        let digits = String(repeating: "8", count: max(limitDigits, typedDigits))
        if precision == 0 {
            return digits
        }
        return digits + "." + String(repeating: "8", count: precision)
    }

    private var fieldWidth: CGFloat {
        let measured = (widthPlaceholder as NSString)
            .size(withAttributes: [.font: AppUIFont.numericInput, .kern: -0.9])
            .width
        return ceil(measured) + 2
    }

    private var range: ClosedRange<Double> {
        minimum...maximum
    }

    private func evaluateValue(_ sanitized: String) {
        let parsed = Double(sanitized)
        value = parsed.flatMap { range.contains($0) ? $0 : nil }
        isInvalid = parsed.map { NumericEntry.isWrong($0, in: range, finished: false) } ?? false
    }

    private func commit() {
        guard let parsed = Double(draft) else {
            draft = ""
            value = nil
            isInvalid = false
            return
        }
        guard range.contains(parsed) else {
            isInvalid = true
            invalidPulseCount &+= 1
            return
        }
        let factor = pow(10.0, Double(precision))
        let rounded = (parsed * factor).rounded() / factor
        value = rounded
        draft = MacroFormat.decimal(rounded, precision: precision)
        isInvalid = false
    }
}
