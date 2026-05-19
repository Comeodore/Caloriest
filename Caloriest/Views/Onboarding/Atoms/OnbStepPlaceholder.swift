import OSLog
import SwiftUI

struct OnbStepPlaceholder: View {

    let stepName: String

    private static let logger = Logger(subsystem: "com.caloriest.app", category: "Onboarding")

    var body: some View {
        Color.clear
            .onAppear { Self.logger.info("Onb.\(stepName, privacy: .public).appear") }
            .onDisappear { Self.logger.info("Onb.\(stepName, privacy: .public).disappear") }
    }
}
