import Foundation
import OSLog

struct LaunchEnvironment {
    let isFirstLaunchOfBuild: @Sendable () -> Bool
    let persistLaunched: @Sendable () -> Void
    let safetyTimeout: Duration

    static let live = LaunchEnvironment(
        isFirstLaunchOfBuild: { FirstLaunchTracker.isFirstLaunchOfBuild() },
        persistLaunched: { FirstLaunchTracker.persistLaunched() },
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

    let isFirstLaunchOfBuild: Bool

    private(set) var appReady: Bool = false
    private(set) var overlayDismissed: Bool = false

    private let env: LaunchEnvironment
    private var launchPersisted: Bool = false

    @MainActor
    init(env: LaunchEnvironment = .live) {
        self.env = env
        FirstLaunchTracker.diagnose()
        isFirstLaunchOfBuild = env.isFirstLaunchOfBuild()
        if isFirstLaunchOfBuild {
            Self.logger.info("[App] LaunchCoordinator init — new binary, static launch overlay (no spin)")
        } else {
            Self.logger.info("[App] LaunchCoordinator init — known binary relaunch, animated overlay")
        }
    }

    @MainActor
    func markReady(_ reason: ReadyReason) {
        guard !appReady else {
            Self.logger.debug("[App] LaunchCoordinator markReady(\(reason.rawValue, privacy: .public)) ignored — already ready")
            return
        }

        persistLaunchedIfNeeded()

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
    private func persistLaunchedIfNeeded() {
        guard !launchPersisted else { return }
        launchPersisted = true
        env.persistLaunched()
        Self.logger.info("[App] LaunchCoordinator persisted build signature — subsequent relaunches animate")
    }

    @MainActor
    func runSafetyTimeout() async {
        try? await Task.sleep(for: env.safetyTimeout)
        guard !overlayDismissed else { return }
        Self.logger.warning("[App] LaunchCoordinator safety timeout fired — force-dismissing overlay")
        appReady = true
        overlayDismissed = true
    }
}
