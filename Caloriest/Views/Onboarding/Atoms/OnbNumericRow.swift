import OSLog
import SwiftUI

private enum OnbNumericRowLog {
    static let logger = Logger(subsystem: "com.caloriest.app", category: "Onboarding")
}

struct OnbNumericRow<Accessory: View>: View {

    private static var invalidPulseDuration: Double {
        0.55
    }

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
    @FocusState.Binding var focused: Bool

    @State private var draft: String = ""
    @State private var isInvalid: Bool = false
    @State private var invalidPulseCount: Int = 0
    @State private var pulseTask: Task<Void, Never>?

    init(
        label: String,
        value: Binding<Double?>,
        focused: FocusState<Bool>.Binding,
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
        focused: FocusState<Bool>.Binding,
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
        .sensoryFeedback(trigger: focused) { _, new in new ? .selection : nil }
        .sensoryFeedback(.warning, trigger: invalidPulseCount)
        .onTapGesture { focused = true }
        .onAppear {
            draft = value.map(format) ?? ""
        }
        .onDisappear {
            pulseTask?.cancel()
            pulseTask = nil
        }
        .onChange(of: value) { _, newValue in
            if !focused {
                draft = newValue.map(format) ?? ""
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
            .font(.system(size: 11.5, weight: .regular))
            .tracking(-0.05)
            .foregroundStyle(hintColor)
            .animation(AppMotion.ease(duration: 0.22), value: isInvalid)
            .animation(AppMotion.ease(duration: 0.22), value: hintIsError)
            .lineLimit(1)
    }

    private var chromedPill: some View {
        pill(usingPlaceholder: false)
            .background(
                RoundedRectangle(cornerRadius: Radius.input, style: .continuous)
                    .fill(backgroundFill)
            )
            .overlay(
                RoundedRectangle(cornerRadius: Radius.input, style: .continuous)
                    .strokeBorder(borderColor, lineWidth: 1)
            )
            .animation(AppMotion.ease(duration: 0.32), value: isInvalid)
            .animation(AppMotion.ease(duration: 0.32), value: hintIsError)
            .animation(AppMotion.ease(duration: 0.22), value: focused)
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
        return "Enter \(Int(minimum))\u{2013}\(Int(maximum)) \(unit)"
    }

    private func pill(usingPlaceholder: Bool) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            if usingPlaceholder {
                Text(widthPlaceholder)
                    .font(AppFont.numericInput)
                    .tracking(-0.9)
                    .fixedSize()
            } else {
                TextField(
                    "",
                    text: $draft,
                    prompt: Text("\u{2014}").foregroundColor(AppColor.Onb.textTer)
                )
                .font(AppFont.numericInput)
                .tracking(-0.9)
                .multilineTextAlignment(.trailing)
                .keyboardType(precision == 0 ? .numberPad : .decimalPad)
                .focused($focused)
                .tint(AppColor.Onb.accent)
                .foregroundStyle(AppColor.Onb.text)
                .fixedSize()
                .onChange(of: draft) { _, _ in evaluateLive() }
                .onChange(of: focused) { _, isFocused in
                    if !isFocused { commit() }
                }
                .onSubmit { commit() }
            }

            Text(unit)
                .font(AppFont.unitLabel)
                .tracking(-0.08)
                .foregroundStyle(AppColor.Onb.textSec)
                .fixedSize(horizontal: true, vertical: false)
                .frame(minWidth: 26, alignment: .leading)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 4)
    }

    private var maxIntDigits: Int {
        max(1, String(Int(maximum)).count)
    }

    private var widthPlaceholder: String {
        if precision == 0 {
            return String(repeating: "8", count: maxIntDigits)
        }
        return String(repeating: "8", count: maxIntDigits) + "."
            + String(repeating: "8", count: precision)
    }

    private func sanitize(_ s: String) -> String {
        let normalized = s.replacingOccurrences(of: ",", with: ".")
        if precision == 0 {
            let digits = normalized.filter(\.isNumber)
            return String(digits.prefix(maxIntDigits))
        }
        let allowed = normalized.filter { ch in ch.isNumber || ch == "." }
        if let dotIndex = allowed.firstIndex(of: ".") {
            let head = String(allowed[..<dotIndex])
                .filter(\.isNumber)
                .prefix(maxIntDigits)
            let tail = allowed[allowed.index(after: dotIndex)...]
                .filter(\.isNumber)
                .prefix(precision)
            return String(head) + "." + String(tail)
        }
        return String(allowed.filter(\.isNumber).prefix(maxIntDigits))
    }

    private func evaluateLive() {
        let sanitized = sanitize(draft)
        if sanitized != draft {
            draft = sanitized
            return
        }
        if sanitized.isEmpty {
            value = nil
            if isInvalid { isInvalid = false }
            return
        }
        guard let parsed = Double(sanitized) else {
            value = nil
            if isInvalid { isInvalid = false }
            return
        }
        if parsed >= minimum, parsed <= maximum {
            value = parsed
            if isInvalid { isInvalid = false }
        } else {
            value = nil
            if !isInvalid { isInvalid = true }
        }
    }

    private func commit() {
        if draft.isEmpty {
            value = nil
            if isInvalid { isInvalid = false }
            return
        }
        if let parsed = Double(draft), parsed >= minimum, parsed <= maximum {
            let factor = pow(10.0, Double(precision))
            let rounded = (parsed * factor).rounded() / factor
            value = rounded
            draft = format(rounded)
            if isInvalid { isInvalid = false }
            return
        }
        OnbNumericRowLog.logger.info(
            "[Onb] OnbNumericRow.invalid label=\(label, privacy: .public) typed=\(draft, privacy: .public)"
        )
        invalidPulseCount &+= 1
        pulseTask?.cancel()
        pulseTask = Task { @MainActor in
            try? await Task.sleep(for: .seconds(Self.invalidPulseDuration))
            if Task.isCancelled { return }
            if !focused {
                draft = ""
            }
        }
    }

    private func format(_ n: Double) -> String {
        if precision == 0 {
            return String(Int(n.rounded()))
        }
        return String(format: "%.\(precision)f", n)
    }
}
