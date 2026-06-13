import CaloriestShared
import OSLog
import SwiftUI

struct LaunchView: View {

    private static let logger: Logger = .caloriest(.appLifecycle)

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(LaunchCoordinator.self) private var launch

    private var motionDisabled: Bool {
        reduceMotion || UITestEnvironment.shouldDisableAnimations || launch.isFirstLaunchOfBuild
    }

    var body: some View {
        LaunchSplash(
            ready: launch.appReady,
            motionDisabled: motionDisabled,
            logContext: "launch",
            onFinished: launch.dismissOverlay
        )
        .onDisappear { Self.logger.info("[App] LaunchView.disappear") }
    }
}
