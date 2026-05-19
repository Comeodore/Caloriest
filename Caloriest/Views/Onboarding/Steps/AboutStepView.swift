import OSLog
import SwiftUI

struct AboutStepView: View {

    let draft: OnboardingDraftViewModel

    let onNext: () -> Void

    private static let logger = Logger(subsystem: "com.caloriest.app", category: "Onboarding")

    var body: some View {
        Color.clear
            .onAppear { Self.logger.info("Onb.about.appear") }
            .onDisappear { Self.logger.info("Onb.about.disappear") }
    }
}
