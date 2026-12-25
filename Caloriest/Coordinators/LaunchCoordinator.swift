import CoreGraphics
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

nonisolated enum LaunchLanding: Equatable {

    struct Ring: Equatable {
        let id: UUID
        let center: CGPoint
        let face: RingFace
    }

    case none
    case awaited
    case landing(Ring)

    var ring: Ring? {
        if case let .landing(ring) = self { return ring }
        return nil
    }
}

@Observable
final nonisolated class LaunchCoordinator {

    enum ReadyReason: String {
        case welcome
        case onboarding
        case waiting
        case today
        case prefetch
        case safetyTimeout
    }

    private static let logger: Logger = .caloriest(.appLifecycle)

    let isFirstLaunchOfBuild: Bool

    private(set) var appReady: Bool = false
    private(set) var readyReason: ReadyReason?
    private(set) var overlayDismissed: Bool = false
    var markIsTurning: Bool = false
    private(set) var landing: LaunchLanding = .none

    private let env: LaunchEnvironment
    private var isOpenForLanding: Bool = false
    private var landingScreen: UUID?
    private var openedScreens: Set<UUID> = []
    private var launchPersisted: Bool = false

    @MainActor
    init(env: LaunchEnvironment = .live) {
        self.env = env
        FirstLaunchTracker.diagnose()
        isFirstLaunchOfBuild = env.isFirstLaunchOfBuild()
    }

    @MainActor
    func markReady(_ reason: ReadyReason) {
        guard !appReady else {
            return
        }

        persistLaunchedIfNeeded()

        Self.logger.info("[App] LaunchCoordinator markReady(\(reason.rawValue, privacy: .public)) — data ready")
        readyReason = reason
        appReady = true
    }

    @MainActor
    func dismissOverlay() {
        guard !overlayDismissed else { return }
        endLanding()
        overlayDismissed = true
    }

    @MainActor
    func openForLanding(on screen: UUID) {
        guard openedScreens.insert(screen).inserted else { return }
        landingScreen = screen
        isOpenForLanding = true
    }

    @MainActor
    func launchScreenLeft(_ screen: UUID) {
        guard screen == landingScreen else { return }
        markIsTurning = false
        endLanding()
    }

    @MainActor
    func awaitLanding() {
        guard isOpenForLanding, landing == .none else { return }
        landing = .awaited
    }

    @MainActor
    func land(on ring: LaunchLanding.Ring) {
        switch landing {
        case .none: break
        case .awaited: landing = .landing(ring)
        case let .landing(current) where current.id == ring.id: landing = .landing(ring)
        case .landing: endLanding()
        }
    }

    @MainActor
    func endLanding() {
        isOpenForLanding = false
        guard landing != .none else { return }
        landing = .none
    }

    @MainActor
    private func persistLaunchedIfNeeded() {
        guard !launchPersisted else { return }
        launchPersisted = true
        env.persistLaunched()
    }

    @MainActor
    func runSafetyTimeout() async {
        try? await Task.sleep(for: env.safetyTimeout)
        guard !overlayDismissed else { return }
        Self.logger.warning("[App] LaunchCoordinator safety timeout fired — force-dismissing overlay")
        appReady = true
        dismissOverlay()
    }
}
