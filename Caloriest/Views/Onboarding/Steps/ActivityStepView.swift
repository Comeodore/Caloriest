import SwiftUI

struct ActivityStepView: View {

    @Bindable var draft: OnboardingDraftViewModel
    let onNext: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            OnbContent {
                OnbHead(
                    title: "How active are you?",
                    sub: "On most days. If you are not sure, choose the lower one"
                )

                ChoiceList(options: ChoiceOption<ActivityLevel>.all, selection: $draft.activity)
                    .padding(.top, 14)

                Spacer(minLength: 0)            }

            OnbCta("Continue", missing: draft.activity == nil ? String(localized: "Choose how active you are") : nil, onTap: onNext)
        }
    }
}
