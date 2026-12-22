import SwiftUI

struct OnbTargetWeightCard: View {

    let draft: OnboardingDraftViewModel
    @Binding var focused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            OnbBento {
                OnbNumericRow(
                    label: String(localized: "Target weight"),
                    value: targetKgBinding,
                    focused: $focused,
                    unit: String(localized: "kg"),
                    minimum: WeightLimits.minKg,
                    maximum: WeightLimits.maxKg,
                    step: 0.1,
                    precision: WeightLimits.precision,
                    hint: problemText,
                    hintIsError: problemText != nil
                ) {
                    deltaChip
                }
                .padding(.vertical, 4)
            }

            if let healthyRangeText {
                Text(healthyRangeText)
                    .font(AppFont.footnote)
                    .foregroundStyle(AppColor.Onb.textSec)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 18)
                    .padding(.top, 10)
            }
        }
    }

    private var deltaChip: some View {
        ZStack(alignment: .trailing) {
            if let deltaText {
                Text(deltaText)
                    .font(AppFont.footnote.weight(.semibold))
                    .monospacedDigit()
                    .foregroundStyle(AppColor.Onb.accent)
                    .lineLimit(1)
                    .fixedSize()
                    .transition(.opacity.combined(with: .offset(y: -4)))
            }
        }
        .animation(AppMotion.ease(duration: AppMotion.Duration.onbFadeUp), value: deltaText)
    }

    private var targetKgBinding: Binding<Double?> {
        Binding(
            get: { draft.targetKg },
            set: { draft.targetKg = $0 }
        )
    }

    private var deltaText: String? {
        guard let delta = draft.targetDeltaKg, draft.targetProblem == nil else { return nil }
        let amount = (delta < 0 ? "−" : "+") + Quantity.number(abs(delta))
        return String(localized: "\(amount) kg from today")
    }

    private var problemText: String? {
        guard !focused else { return nil }
        switch draft.targetProblem {
        case let .mustBeBelow(kg):
            return String(localized: "To lose weight, enter less than \(kg.formatted()) kg")
        case let .mustBeAbove(kg):
            return String(localized: "To gain weight, enter more than \(kg.formatted()) kg")
        case nil:
            return nil
        }
    }

    private var healthyRangeText: LocalizedStringKey? {
        guard let range = draft.healthyRangeKg else { return nil }
        return "Healthy range for your height: \(range.lowerBound.formatted())\u{2013}\(range.upperBound.formatted()) kg"
    }
}

struct LowTargetWeightAlert: ViewModifier {

    let draft: OnboardingDraftViewModel
    @Binding var isPresented: Bool
    let onKeep: () -> Void
    let onChange: () -> Void

    func body(content: Content) -> some View {
        content.alert("Is \((draft.targetKg ?? 0).formatted()) kg right?", isPresented: $isPresented) {
            Button("Keep this target", action: onKeep)
            Button("Change", role: .cancel, action: onChange)
        } message: {
            if let range = draft.healthyRangeKg {
                Text("It is below the healthy range for your height, \(range.lowerBound.formatted())\u{2013}\(range.upperBound.formatted()) kg.")
            }
        }
    }
}
