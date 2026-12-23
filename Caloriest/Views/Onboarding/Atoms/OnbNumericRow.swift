import SwiftUI
import UIKit

struct OnbNumericRow<Accessory: View>: View {

    private static var kerning: CGFloat {
        -0.9
    }

    let label: String
    let unit: String
    let limit: NumericLimit
    let isWrong: Bool
    let hintAsSubtitle: Bool
    let accessory: Accessory
    @Binding var value: Double?
    @Binding var focused: Bool

    @Environment(\.formHint) private var formHint
    @State private var draft: String = ""
    @State private var isInvalid: Bool = false
    @State private var invalidPulseCount: Int = 0

    init(
        label: String,
        value: Binding<Double?>,
        focused: Binding<Bool>,
        unit: String,
        limit: NumericLimit,
        isWrong: Bool = false,
        hintAsSubtitle: Bool = false,
        @ViewBuilder accessory: () -> Accessory
    ) {
        self.label = label
        self._value = value
        self._focused = focused
        self.unit = unit
        self.limit = limit
        self.isWrong = isWrong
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
        limit: NumericLimit,
        isWrong: Bool = false,
        hintAsSubtitle: Bool = false
    ) {
        self.init(
            label: label,
            value: value,
            focused: focused,
            unit: unit,
            limit: limit,
            isWrong: isWrong,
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
        .hintOnProblem(isInvalid ? limit.message : nil, in: formHint)
        .onChange(of: invalidPulseCount) { _, _ in formHint.wrappedValue = .problem(limit.message) }
        .onAppear {
            draft = value.map { MacroFormat.decimal($0, precision: limit.precision) } ?? ""
        }
        .onChange(of: value) { _, newValue in
            if !focused {
                draft = newValue.map { MacroFormat.decimal($0, precision: limit.precision) } ?? ""
            }
        }
    }

    private var subtitleLayout: some View {
        HStack(alignment: .center, spacing: 14) {
            VStack(alignment: .leading, spacing: 4) {
                labelText
                hintTextView
            }
            .lineLimit(1)
            .minimumScaleFactor(0.7)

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
        Text(limit.message)
            .font(.system(size: 11.5))
            .tracking(-0.05)
            .foregroundStyle(AppColor.Onb.textTer)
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
            .animation(AppMotion.ease(duration: AppMotion.Duration.segmentedThumb), value: showsProblem)
            .animation(AppMotion.ease(duration: AppMotion.Duration.segmentedThumb), value: focused)
    }

    private var showsProblem: Bool {
        isInvalid || isWrong
    }

    private var backgroundFill: Color {
        if showsProblem {
            return AppColor.Onb.negative.opacity(0.14)
        }
        if focused {
            return AppColor.Onb.tint
        }
        return .clear
    }

    private var borderColor: Color {
        showsProblem ? AppColor.Onb.negative.opacity(0.55) : .clear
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
                limit: limit,
                font: AppUIFont.numericInput,
                textColor: UIColor(AppColor.Onb.text),
                tintColor: UIColor(AppColor.Onb.accent),
                width: fieldWidth,
                placeholder: "\u{2014}",
                placeholderColor: UIColor(AppColor.Onb.textTer),
                kerning: Self.kerning,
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

    private var fieldWidth: CGFloat {
        AppUIFont.numericInput.width(of: limit, kerning: Self.kerning)
    }

    private func evaluateValue(_ sanitized: String) {
        let parsed = Double(sanitized)
        value = parsed.flatMap { limit.range.contains($0) ? $0 : nil }
        isInvalid = parsed.map { NumericEntry.isWrong($0, in: limit.range, finished: false) } ?? false
    }

    private func commit() {
        guard let parsed = Double(draft) else {
            draft = ""
            value = nil
            isInvalid = false
            return
        }
        guard limit.range.contains(parsed) else {
            isInvalid = true
            invalidPulseCount &+= 1
            return
        }
        let factor = pow(10.0, Double(limit.precision))
        let rounded = (parsed * factor).rounded() / factor
        value = rounded
        draft = MacroFormat.decimal(rounded, precision: limit.precision)
        isInvalid = false
    }
}
