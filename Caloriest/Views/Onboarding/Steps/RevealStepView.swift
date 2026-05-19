import SwiftUI

struct RevealStepView: View {

    let draft: OnboardingDraftViewModel

    let uid: String

    let onFinished: () -> Void

    var body: some View {
        OnbStepPlaceholder(stepName: "reveal")
    }
}
