import SwiftUI

struct GoalStepView: View {

    @Bindable var draft: OnboardingDraftViewModel
    let onNext: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            OnbContent {
                OnbHead(
                    title: "What are you here for?",
                    sub: "Choose the direction. The pace comes later"
                )

                OnbGoalList(selection: $draft.goal)
                    .padding(.top, 14)

                Spacer(minLength: 0)

                OnbWhy("You can change your goal later in your profile")
            }

            OnbCta("Continue", missing: draft.goal == nil ? String(localized: "Choose a goal") : nil, onTap: onNext)
        }
    }
}
