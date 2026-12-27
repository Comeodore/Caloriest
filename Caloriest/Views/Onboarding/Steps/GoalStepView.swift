import SwiftUI

struct GoalStepView: View {

    @Bindable var draft: OnboardingDraftViewModel
    let onNext: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            OnbContent {
                OnbHead(
                    title: "What is your goal?",
                    sub: "Choose the direction. You set the pace at the end"
                )

                ChoiceList(options: ChoiceOption<Goal>.all, selection: $draft.goal)
                    .padding(.top, 14)

                Spacer(minLength: 0)

                OnbWhy("You can change your goal later in your profile")
            }

            OnbCta("Continue", missing: draft.goal == nil ? String(localized: "Choose a goal") : nil, onTap: onNext)
        }
    }
}
