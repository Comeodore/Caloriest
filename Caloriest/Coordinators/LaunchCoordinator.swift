import Foundation
import OSLog

struct LaunchEnvironment {
    let isRunningUITests: @Sendable () -> Bool
    let shouldHoldLaunch: @Sendable () -> Bool
    let safetyTimeout: Duration

    static let live = LaunchEnvironment(
        isRunningUITests: { UITestEnvironment.isRunningUITests },
        shouldHoldLaunch: { UITestEnvironment.shouldHoldLaunch },
        safetyTimeout: .seconds(6)
    )
}

@Observable
final nonisolated class LaunchCoordinator {

    enum ReadyReason: String {
        case welcome
        case onboarding
        case today
        case prefetch
        case safetyTimeout
    }

    private static let logger: Logger = .caloriest(.appLifecycle)

    private(set) var appReady: Bool = false
    private(set) var overlayDismissed: Bool = false

    private let env: LaunchEnvironment

    @MainActor
    init(env: LaunchEnvironment = .live) {
        self.env = env
        if env.isRunningUITests() {
            Self.logger.info("[App] LaunchCoordinator init — UI-test mode, real signals dismiss overlay")
        } else {
            Self.logger.info("[App] LaunchCoordinator init — launch overlay animates")
        }
    }

    @MainActor
    func markReady(_ reason: ReadyReason) {
        if env.shouldHoldLaunch() {
            Self.logger.info("[App] LaunchCoordinator markReady(\(reason.rawValue, privacy: .public)) suppressed — hold-launch test mode")
            return
        }
        guard !appReady else {
            Self.logger.debug("[App] LaunchCoordinator markReady(\(reason.rawValue, privacy: .public)) ignored — already ready")
            return
        }

        Self.logger.info("[App] LaunchCoordinator markReady(\(reason.rawValue, privacy: .public)) — data ready")
        appReady = true
    }

    @MainActor
    func dismissOverlay() {
        guard !overlayDismissed else { return }
        overlayDismissed = true
        Self.logger.info("[App] LaunchCoordinator dismissOverlay — ring docked at storyboard pose, overlay hidden")
    }

    @MainActor
    func runSafetyTimeout() async {
        if env.shouldHoldLaunch() {
            Self.logger.info("[App] LaunchCoordinator safety timeout disabled — hold-launch test mode")
            return
        }
        try? await Task.sleep(for: env.safetyTimeout)
        guard !overlayDismissed else { return }
        Self.logger.warning("[App] LaunchCoordinator safety timeout fired — force-dismissing overlay")
        appReady = true
        overlayDismissed = true
    }
}
