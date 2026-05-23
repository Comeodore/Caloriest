import OSLog
import SwiftUI

private enum OnbNumericRowLog {
    static let logger = Logger(subsystem: "com.caloriest.app", category: "Onboarding")
}

private struct OnbNumericRowPillWidthPreferenceKey: PreferenceKey {

    static let defaultValue: CGFloat = 0

    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = max(value, nextValue())
    }
}

private struct OnbNumericRowPillWidthEnvironmentKey: EnvironmentKey {

    static let defaultValue: CGFloat = 0
}

extension EnvironmentValues {

    fileprivate var onbNumericRowPillWidth: CGFloat {
        get { self[OnbNumericRowPillWidthEnvironmentKey.self] }
        set { self[OnbNumericRowPillWidthEnvironmentKey.self] = newValue }
    }
}

extension View {

    func onbNumericRowGroup() -> some View {
        modifier(OnbNumericRowGroupModifier())
    }
}

private struct OnbNumericRowGroupModifier: ViewModifier {

    @State private var maxPillWidth: CGFloat = 0

    func body(content: Content) -> some View {
        content
            .environment(\.onbNumericRowPillWidth, maxPillWidth)
            .onPreferenceChange(OnbNumericRowPillWidthPreferenceKey.self) { newValue in
                if newValue > maxPillWidth { maxPillWidth = newValue }
            }
    }
}

struct OnbNumericRow<Accessory: View>: View {

    let label: String

    let unit: String

    let minimum: Double

    let maximum: Double

    let step: Double

    let precision: Int

    let customHint: String?

    let accessory: Accessory

    @Binding var value: Double?

    @State private var draft: String = ""

    @State private var isInvalid: Bool = false

    @State private var invalidPulseCount: Int = 0

    @State private var pulseTask: Task<Void, Never>?

    @FocusState.Binding var focused: Bool

    @Environment(\.onbNumericRowPillWidth) private var groupPillWidth: CGFloat

    private static var invalidPulseDuration: Double { 0.55 }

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
        hint: String? = nil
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
            accessory: { EmptyView() }
        )
    }
}

extension OnbNumericRow {

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .center) {
                Text(label)
                    .font(AppFont.footnote)
                    .fontWeight(.medium)
                    .tracking(0.52)
                    .textCase(.uppercase)
                    .foregroundStyle(AppColor.Onb.textSec)

                Spacer(minLength: 0)

                ZStack(alignment: .trailing) {
                    pill(usingPlaceholder: true)
                        .hidden()
                        .accessibilityHidden(true)
                        .background(
                            GeometryReader { geo in
                                Color.clear.preference(
                                    key: OnbNumericRowPillWidthPreferenceKey.self,
                                    value: geo.size.width
                                )
                            }
                        )

                    pill(usingPlaceholder: false)
                        .frame(minWidth: groupPillWidth, alignment: .trailing)
                        .background(
                            RoundedRectangle(cornerRadius: Radius.input, style: .continuous)
                                .fill(backgroundFill)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: Radius.input, style: .continuous)
                                .strokeBorder(borderColor, lineWidth: 1)
                        )
                        .animation(AppMotion.ease(duration: 0.32), value: isInvalid)
                        .animation(AppMotion.ease(duration: 0.22), value: focused)
                }
            }

            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(hintText)
                    .font(.system(size: 11.5, weight: .regular))
                    .tracking(-0.05)
                    .foregroundStyle(hintColor)
                    .animation(AppMotion.ease(duration: 0.22), value: isInvalid)
                    .lineLimit(1)

                Spacer(minLength: 0)

                accessory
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

    private var backgroundFill: Color {
        if isInvalid {
            return AppColor.Onb.negative.opacity(0.14)
        }
        if focused {
            return AppColor.Onb.tint
        }
        return .clear
    }

    private var borderColor: Color {
        isInvalid ? AppColor.Onb.negative.opacity(0.55) : .clear
    }

    private var hintColor: Color {
        isInvalid ? AppColor.Onb.negative : AppColor.Onb.textTer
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
            "OnbNumericRow.invalid label=\(label, privacy: .public) typed=\(draft, privacy: .public)"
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
