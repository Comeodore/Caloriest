import SwiftUI

struct OnbTargetWeightCard: View {

    let draft: OnboardingDraftViewModel
    @Binding var focused: Bool

    @Environment(\.formHint) private var formHint

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            OnbBento {
                OnbNumericRow(
                    label: String(localized: "Target weight"),
                    value: targetKgBinding,
                    focused: $focused,
                    unit: String(localized: "kg"),
                    limit: .weight,
                    isWrong: problemText != nil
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
        .hintOnProblem(problemText, in: formHint)
    }

    private var deltaChip: some View {
        ZStack(alignment: .trailing) {
            Text(verbatim: " ")
            if let deltaText {
                Text(deltaText)
                    .monospacedDigit()
                    .foregroundStyle(AppColor.Onb.accent)
                    .lineLimit(1)
                    .fixedSize()
                    .transition(.opacity)
            }
        }
        .font(AppFont.footnote.weight(.semibold))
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
        focused ? nil : draft.targetProblem?.message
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
