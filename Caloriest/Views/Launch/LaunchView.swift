import SwiftUI

struct LaunchView: View {

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(LaunchCoordinator.self) private var launch

    private var motionDisabled: Bool {
        reduceMotion || launch.isFirstLaunchOfBuild
    }

    var body: some View {
        LaunchSplash(
            ready: launch.appReady,
            motionDisabled: motionDisabled,
            logContext: "launch",
            onFinished: launch.dismissOverlay
        )
    }
}
