import SwiftUI

struct OnbNumericRow: View {

    let label: String

    let unit: String

    let minimum: Double

    let maximum: Double

    let step: Double

    let precision: Int

    @Binding var value: Double

    @State private var draft: String = ""

    @FocusState private var focused: Bool

    init(
        label: String,
        value: Binding<Double>,
        unit: String,
        minimum: Double,
        maximum: Double,
        step: Double = 1,
        precision: Int = 0
    ) {
        self.label = label
        self._value = value
        self.unit = unit
        self.minimum = minimum
        self.maximum = maximum
        self.step = step
        self.precision = precision
    }

    var body: some View {
        HStack(alignment: .center) {
            Text(label)
                .font(AppFont.footnote)
                .fontWeight(.medium)
                .tracking(0.52)
                .textCase(.uppercase)
                .foregroundStyle(AppColor.Onb.textSec)

            Spacer(minLength: 0)

            HStack(alignment: .firstTextBaseline, spacing: 6) {
                TextField("", text: $draft)
                    .font(AppFont.numericInput)
                    .tracking(-0.9)
                    .multilineTextAlignment(.trailing)
                    .keyboardType(.decimalPad)
                    .focused($focused)
                    .tint(AppColor.Onb.accent)
                    .foregroundStyle(AppColor.Onb.text)
                    .fixedSize()
                    .onChange(of: draft) { _, newValue in
                        let sanitized = sanitize(newValue)
                        if sanitized != newValue {
                            draft = sanitized
                        }
                    }
                    .onChange(of: focused) { _, isFocused in
                        if !isFocused { commit() }
                    }
                    .onSubmit { commit() }

                Text(unit)
                    .font(AppFont.unitLabel)
                    .tracking(-0.08)
                    .foregroundStyle(AppColor.Onb.textSec)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .background(
                RoundedRectangle(cornerRadius: Radius.input, style: .continuous)
                    .fill(focused ? AppColor.Onb.tint : .clear)
            )
            .animation(AppMotion.ease(duration: 0.22), value: focused)
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 18)
        .frame(minHeight: 44)
        .contentShape(Rectangle())
        .sensoryFeedback(trigger: focused) { _, new in new ? .selection : nil }
        .onTapGesture { focused = true }
        .onAppear { draft = format(value) }
        .onChange(of: value) { _, newValue in
            if !focused { draft = format(newValue) }
        }
    }

    private func sanitize(_ s: String) -> String {
        let allowed = s.filter { ch in ch.isNumber || ch == "." }
        if let dotIndex = allowed.firstIndex(of: ".") {
            let head = allowed[..<dotIndex]
            let rest = allowed[allowed.index(after: dotIndex)...].filter { ch in ch.isNumber }
            return String(head) + "." + String(rest)
        }
        return String(allowed)
    }

    private func commit() {
        var parsed = Double(draft) ?? value
        parsed = max(minimum, min(maximum, parsed))
        let factor = pow(10.0, Double(precision))
        parsed = (parsed * factor).rounded() / factor
        value = parsed
        draft = format(parsed)
    }

    private func format(_ n: Double) -> String {
        if precision == 0 {
            return String(Int(n.rounded()))
        }
        return String(format: "%.\(precision)f", n)
    }
}
