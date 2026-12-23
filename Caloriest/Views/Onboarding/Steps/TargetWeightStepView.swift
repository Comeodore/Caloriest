import SwiftUI

struct TargetWeightStepView: View {

    let draft: OnboardingDraftViewModel
    let onNext: () -> Void

    @State private var targetFocused: Bool = false
    @State private var confirmsLowTarget: Bool = false

    private var missing: String? {
        guard draft.targetKg != nil else { return String(localized: "Enter your target weight") }
        return draft.targetProblem?.message
    }

    var body: some View {
        VStack(spacing: 0) {
            OnbContent {
                OnbHead(
                    title: "Where do you want to land?",
                    sub: "You can change it any time"
                )

                OnbTargetWeightCard(draft: draft, focused: $targetFocused)
                    .padding(.top, 14)

                Spacer(minLength: 0)

                OnbWhy("Next you choose how fast you want to get there")
            }

            OnbCta("Continue", missing: missing, onMissing: { targetFocused = true }, onTap: handleContinue)
        }
        .modifier(
            LowTargetWeightAlert(draft: draft, isPresented: $confirmsLowTarget, onKeep: onNext) {
                targetFocused = true
            }
        )
    }

    private func handleContinue() {
        targetFocused = false
        if draft.targetIsBelowHealthy {
            confirmsLowTarget = true
        } else {
            onNext()
        }
    }
}
