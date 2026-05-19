import SwiftUI

struct PaceStepView: View {

    let draft: OnboardingDraftViewModel

    let onNext: () -> Void

    var body: some View {
        OnbStepPlaceholder(stepName: "pace")
    }
}
