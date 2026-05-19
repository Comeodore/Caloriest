import OSLog
import SwiftUI

struct RevealStepView: View {

    let draft: OnboardingDraftViewModel

    let uid: String

    let onFinished: () -> Void

    private static let logger = Logger(subsystem: "com.caloriest.app", category: "Onboarding")

    var body: some View {
        Color.clear
            .onAppear { Self.logger.info("Onb.reveal.appear") }
            .onDisappear { Self.logger.info("Onb.reveal.disappear") }
    }
}
