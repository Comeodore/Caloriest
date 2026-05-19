import OSLog
import SwiftUI

struct ActivityStepView: View {

    let draft: OnboardingDraftViewModel

    let onNext: () -> Void

    private static let logger = Logger(subsystem: "com.caloriest.app", category: "Onboarding")

    var body: some View {
        Color.clear
            .onAppear { Self.logger.info("Onb.activity.appear") }
            .onDisappear { Self.logger.info("Onb.activity.disappear") }
    }
}
