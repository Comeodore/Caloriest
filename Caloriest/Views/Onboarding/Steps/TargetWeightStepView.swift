import SwiftUI

struct TargetWeightStepView: View {

    let draft: OnboardingDraftViewModel
    let onNext: () -> Void

    @State private var confirmsLowTarget: Bool = false

    var body: some View {
        VStack(spacing: 0) {
            OnbContent {
                OnbHead(
                    title: "Your target weight",
                    sub: "Next you choose how fast you want to get there"
                )
                OnbTargetWeightCard(draft: draft)
                    .padding(.top, 14)
                Spacer(minLength: 0)
                OnbWhy("You can change it any time")
            }
            OnbCta("Continue", missing: draft.noTargetText, onTap: handleContinue)
        }
        .modifier(LowTargetWeightAlert(draft: draft, isPresented: $confirmsLowTarget, onKeep: onNext))
    }

    private func handleContinue() {
        if draft.targetIsBelowHealthy {
            confirmsLowTarget = true
        } else {
            onNext()
        }
    }
}
