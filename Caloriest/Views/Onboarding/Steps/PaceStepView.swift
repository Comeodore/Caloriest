import OSLog
import SwiftUI

struct PaceStepView: View {

    let draft: OnboardingDraftViewModel

    let onNext: () -> Void

    private static let logger = Logger(subsystem: "com.caloriest.app", category: "Onboarding")

    var body: some View {
        Color.clear
            .onAppear { Self.logger.info("Onb.pace.appear") }
            .onDisappear { Self.logger.info("Onb.pace.disappear") }
    }
}
