import SwiftUI

struct ActivityStepView: View {

    @Bindable var draft: OnboardingDraftViewModel
    let onNext: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            OnbContent {
                OnbHead(
                    title: "How active are you?",
                    sub: "Most days, on average"
                )

                OnbActivityList(selection: $draft.activity)
                    .padding(.top, 14)

                Spacer(minLength: 0)

                OnbWhy("Not sure? Choose the lower one. You can change it later in your profile")
            }

            OnbCta("Continue", missing: draft.activity == nil ? String(localized: "Choose how active you are") : nil, onTap: onNext)
        }
    }
}
