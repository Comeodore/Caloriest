import SwiftUI

struct ActivityStepView: View {

    let draft: OnboardingDraftViewModel

    let onNext: () -> Void

    var body: some View {
        OnbStepPlaceholder(stepName: "activity")
    }
}
