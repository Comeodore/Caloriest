import os
import XCTest
@testable import Caloriest

@MainActor
final class LaunchCoordinatorTests: BaseTestCase {

    private final nonisolated class MockLaunchClock: Sendable {
        private let storage: OSAllocatedUnfairLock<ContinuousClock.Instant>

        init(start: ContinuousClock.Instant = ContinuousClock.now) {
            storage = OSAllocatedUnfairLock(initialState: start)
        }

        func advance(by duration: Duration) {
            storage.withLock { $0 = $0.advanced(by: duration) }
        }

        var now: @Sendable () -> ContinuousClock.Instant {
            { [storage] in storage.withLock { $0 } }
        }
    }

    private func makeEnv(
        clock: MockLaunchClock,
        isRunningUITests: Bool = false,
        shouldHoldLaunch: Bool = false,
        safetyTimeout: Duration = .seconds(6)
    ) -> LaunchEnvironment {
        LaunchEnvironment(
            now: clock.now,
            isRunningUITests: { isRunningUITests },
            shouldHoldLaunch: { shouldHoldLaunch },
            safetyTimeout: safetyTimeout
        )
    }

    func test_markReady_coldLaunchAfterMinimumDisplayElapsed_flipsAppReady_perSchema51() {
        let clock = MockLaunchClock()
        let coordinator = LaunchCoordinator(env: makeEnv(clock: clock))
        XCTAssertFalse(coordinator.appReady, "Pre-condition: overlay shown on cold launch (appReady starts false)")

        clock.advance(by: .milliseconds(1500))
        coordinator.markReady(.today)

        XCTAssertTrue(coordinator.appReady,
                      "CLAUDE.md §5.1 + LaunchCoordinator: cold-launch minimumDisplay is one ring-spin cycle (1500ms = " +
                          "AppMotion.Duration.launchSpin 1.5s), so at least one full 360deg revolution renders before dismiss. " +
                          "When markReady fires after that window has already elapsed, appReady flips synchronously " +
                          "(the immediate-flip branch `if elapsed >= minimumDisplay`). " +
                          "Spec source: LaunchCoordinator.coldLaunchMinimumDisplay = launchSpin × 1000ms for the non-UI-test branch.")
    }

    func test_markReady_coldLaunchBeforeMinimumDisplay_defersFlip_thenFlipsAfterRemaining_perSchema51() async {
        let clock = MockLaunchClock()
        let coordinator = LaunchCoordinator(env: makeEnv(clock: clock))

        clock.advance(by: .milliseconds(1470))
        coordinator.markReady(.today)

        XCTAssertFalse(coordinator.appReady,
                       "LaunchCoordinator: when markReady fires 1470ms into the 1500ms (one spin cycle) minimum-display " +
                           "window, appReady does NOT flip synchronously — the deferral branch schedules a Task to sleep the " +
                           "remaining 30ms first. Spec source: `let remaining = minimumDisplay - elapsed` then a deferred Task. " +
                           "1500ms minimum-display (one launchSpin cycle) is the spec value seeded in LaunchCoordinator.init.")

        try? await pollAppReady(coordinator, timeout: .seconds(1))

        XCTAssertTrue(coordinator.appReady,
                      "LaunchCoordinator: after the deferred Task sleeps the remaining min-display window, it flips appReady. " +
                          "Spec source: the deferralTask body `try? await Task.sleep(for: remaining)` then `appReady = true`.")
    }

    func test_markReady_calledTwice_isIdempotent_secondCallDoesNotReflip_perSchema51() {
        let clock = MockLaunchClock()
        let coordinator = LaunchCoordinator(env: makeEnv(clock: clock))

        clock.advance(by: .milliseconds(1500))
        coordinator.markReady(.onboarding)
        XCTAssertTrue(coordinator.appReady, "Pre-condition: first markReady flips appReady after min-display")

        coordinator.markReady(.today)

        XCTAssertTrue(coordinator.appReady,
                      "LaunchCoordinator: once appReady is true, a second markReady is a no-op (the guard " +
                          "`!appReady, deferralTask == nil` returns early). The overlay is dismissed exactly once. " +
                          "Spec source: LaunchCoordinator.markReady idempotency guard.")
    }

    func test_markReady_uiTestMode_minimumDisplayIsZero_flipsImmediately_perSchema126() {
        let clock = MockLaunchClock()
        let coordinator = LaunchCoordinator(env: makeEnv(clock: clock, isRunningUITests: true))

        coordinator.markReady(.today)

        XCTAssertTrue(coordinator.appReady,
                      "CLAUDE.md §12.6 (--disable-animations / UI-test mode): in UI-test mode the minimumDisplay is .zero, " +
                          "so the first real-signal markReady flips appReady immediately with no deferral (elapsed 0 >= .zero). " +
                          "Spec source: LaunchCoordinator.init `if env.isRunningUITests() { minimumDisplay = .zero }`.")
    }

    func test_markReady_holdLaunchTestMode_isSuppressed_appReadyStaysFalse_perSchema126() {
        let clock = MockLaunchClock()
        let coordinator = LaunchCoordinator(env: makeEnv(clock: clock, shouldHoldLaunch: true))

        clock.advance(by: .milliseconds(1500))
        coordinator.markReady(.today)

        XCTAssertFalse(coordinator.appReady,
                       "CLAUDE.md §12.6 (--hold-launch test mode): markReady is suppressed so a UI test can assert the " +
                           "launch overlay stays on screen. appReady remains false even after the min-display window elapsed. " +
                           "Spec source: LaunchCoordinator.markReady leading guard `if env.shouldHoldLaunch() { return }`.")
    }

    func test_runSafetyTimeout_forceFlipsAppReady_withNoMarkReady_perSchema51() async {
        let clock = MockLaunchClock()
        let coordinator = LaunchCoordinator(env: makeEnv(clock: clock, safetyTimeout: .milliseconds(20)))
        XCTAssertFalse(coordinator.appReady, "Pre-condition: appReady starts false, no markReady has fired")

        await coordinator.runSafetyTimeout()

        XCTAssertTrue(coordinator.appReady,
                      "LaunchCoordinator: the safety timeout (6s in production) force-flips appReady even if no markReady " +
                          "ever fired — the overlay can never wedge the app permanently. Spec source: runSafetyTimeout " +
                          "`try? await Task.sleep(for: env.safetyTimeout)` then `appReady = true`. Production timeout is 6s " +
                          "(LaunchEnvironment.live.safetyTimeout); the test injects 20ms for determinism.")
    }

    func test_runSafetyTimeout_holdLaunchTestMode_doesNotFlip_perSchema126() async {
        let clock = MockLaunchClock()
        let coordinator = LaunchCoordinator(env: makeEnv(clock: clock, shouldHoldLaunch: true, safetyTimeout: .milliseconds(20)))

        await coordinator.runSafetyTimeout()

        XCTAssertFalse(coordinator.appReady,
                       "CLAUDE.md §12.6 (--hold-launch test mode): the safety timeout is disabled in hold-launch mode so " +
                           "the overlay stays pinned for the UI test. Spec source: runSafetyTimeout leading guard " +
                           "`if env.shouldHoldLaunch() { return }`.")
    }

    func test_runSafetyTimeout_afterAlreadyReady_isNoOp_perSchema51() async {
        let clock = MockLaunchClock()
        let coordinator = LaunchCoordinator(env: makeEnv(clock: clock, safetyTimeout: .milliseconds(20)))
        clock.advance(by: .milliseconds(1500))
        coordinator.markReady(.today)
        XCTAssertTrue(coordinator.appReady, "Pre-condition: appReady already true via markReady")

        await coordinator.runSafetyTimeout()

        XCTAssertTrue(coordinator.appReady,
                      "LaunchCoordinator: runSafetyTimeout's `guard !appReady else { return }` means once the real signal " +
                          "already flipped appReady, the timeout is a no-op (no second flip, no state churn). " +
                          "Spec source: runSafetyTimeout post-sleep guard.")
    }

    func test_live_safetyTimeoutIsSixSeconds_matchesSpec_perSchema51() {
        XCTAssertEqual(LaunchEnvironment.live.safetyTimeout, .seconds(6),
                       "LaunchCoordinator production safety timeout is 6 seconds — the documented force-flip ceiling. " +
                           "Spec source: LaunchEnvironment.live `safetyTimeout: .seconds(6)`; the call-site default " +
                           "(LaunchCoordinator() → .live) keeps production behaviour identical to before the clock seam landed.")
    }

    func test_coldLaunchMinimumDisplay_equalsOneRingSpinCycle_perSchema51() {
        XCTAssertEqual(LaunchCoordinator.coldLaunchMinimumDisplay, .milliseconds(1500),
                       "Owner directive: the launch overlay must render at least one full 360deg ring revolution before " +
                           "it can dismiss, even if the destination's data arrived earlier. One revolution = " +
                           "AppMotion.Duration.launchSpin (1.5s). 1.5s also lands the ring back at its start angle for a clean cut. " +
                           "Spec source: README.md:68 (ring spin 1.5s) + the cold-launch min-display directive.")
        XCTAssertEqual(LaunchCoordinator.coldLaunchMinimumDisplay,
                       .milliseconds(Int(AppMotion.Duration.launchSpin * 1000)),
                       "The cold-launch min-display is derived from the spin duration, not a magic 1500. " +
                           "Spec source: LaunchCoordinator.coldLaunchMinimumDisplay = launchSpin × 1000ms.")
    }

    private func pollAppReady(_ coordinator: LaunchCoordinator, timeout: Duration) async throws {
        let deadline = ContinuousClock.now.advanced(by: timeout)
        while ContinuousClock.now < deadline {
            if coordinator.appReady { return }
            try await Task.sleep(for: .milliseconds(10))
        }
    }
}
