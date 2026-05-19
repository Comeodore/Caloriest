import SwiftUI

struct GoalStepView: View {

    let draft: OnboardingDraftViewModel

    let onNext: () -> Void

    var body: some View {
        OnbStepPlaceholder(stepName: "goal")
    }
}
