import SwiftUI

struct AboutStepView: View {

    let draft: OnboardingDraftViewModel

    let onNext: () -> Void

    var body: some View {
        OnbStepPlaceholder(stepName: "about")
    }
}
