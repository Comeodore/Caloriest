import OSLog
import SwiftUI

struct GoalStepView: View {

    let draft: OnboardingDraftViewModel

    let onNext: () -> Void

    private static let logger = Logger(subsystem: "com.caloriest.app", category: "Onboarding")

    var body: some View {
        Color.clear
            .onAppear { Self.logger.info("Onb.goal.appear") }
            .onDisappear { Self.logger.info("Onb.goal.disappear") }
    }
}
