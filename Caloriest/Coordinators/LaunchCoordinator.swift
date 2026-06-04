import Foundation
import OSLog

struct LaunchEnvironment {
    let now: @Sendable () -> ContinuousClock.Instant
    let isRunningUITests: @Sendable () -> Bool
    let shouldHoldLaunch: @Sendable () -> Bool
    let safetyTimeout: Duration

    static let live = LaunchEnvironment(
        now: { ContinuousClock.now },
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
        case safetyTimeout
    }

    private static let logger: Logger = .caloriest(.appLifecycle)

    nonisolated static let coldLaunchMinimumDisplay: Duration = .milliseconds(Int(AppMotion.Duration.launchSpin * 1000))

    private(set) var appReady: Bool = false

    private let env: LaunchEnvironment
    private let launchedAt: ContinuousClock.Instant
    private let minimumDisplay: Duration
    private var deferralTask: Task<Void, Never>?

    @MainActor
    init(env: LaunchEnvironment = .live) {
        self.env = env
        launchedAt = env.now()
        if env.isRunningUITests() {
            minimumDisplay = .zero
            Self.logger.info("[App] LaunchCoordinator init — UI-test mode, min-display 0, real signals dismiss overlay")
        } else {
            minimumDisplay = Self.coldLaunchMinimumDisplay
            Self.logger.info("[App] LaunchCoordinator init — cold launch, overlay shown, min-display one spin cycle")
        }
    }

    @MainActor
    func markReady(_ reason: ReadyReason) {
        if env.shouldHoldLaunch() {
            Self.logger.info("[App] LaunchCoordinator markReady(\(reason.rawValue, privacy: .public)) suppressed — hold-launch test mode")
            return
        }
        guard !appReady, deferralTask == nil else {
            Self.logger.debug("[App] LaunchCoordinator markReady(\(reason.rawValue, privacy: .public)) ignored — already ready/pending")
            return
        }

        let elapsed = env.now() - launchedAt
        if elapsed >= minimumDisplay {
            Self.logger.info("[App] LaunchCoordinator markReady(\(reason.rawValue, privacy: .public)) — flipping appReady now")
            appReady = true
            return
        }

        let remaining = minimumDisplay - elapsed
        Self.logger
            .info(
                "[App] LaunchCoordinator markReady(\(reason.rawValue, privacy: .public)) — deferring \(remaining.milliseconds, privacy: .public)ms for min-display"
            )
        deferralTask = Task { @MainActor in
            try? await Task.sleep(for: remaining)
            guard !Task.isCancelled, !appReady else { return }
            Self.logger.info("[App] LaunchCoordinator min-display elapsed — flipping appReady")
            appReady = true
        }
    }

    @MainActor
    func runSafetyTimeout() async {
        if env.shouldHoldLaunch() {
            Self.logger.info("[App] LaunchCoordinator safety timeout disabled — hold-launch test mode")
            return
        }
        try? await Task.sleep(for: env.safetyTimeout)
        guard !appReady else { return }
        Self.logger.warning("[App] LaunchCoordinator safety timeout fired — force-flipping appReady")
        deferralTask?.cancel()
        deferralTask = nil
        appReady = true
    }
}

extension Duration {
    fileprivate var milliseconds: Int {
        let (seconds, attoseconds) = components
        return Int(seconds * 1000 + attoseconds / 1_000_000_000_000_000)
    }
}
