import os
import XCTest
@testable import Caloriest

@MainActor
final class LaunchCoordinatorTests: BaseTestCase {

    private func makeEnv(
        isRunningUITests: Bool = false,
        shouldHoldLaunch: Bool = false,
        isFirstLaunchOfBuild: Bool = false,
        forcedLaunchStatic: @escaping @Sendable () -> Bool? = { nil },
        persistLaunched: @escaping @Sendable () -> Void = {},
        safetyTimeout: Duration = .seconds(6)
    ) -> LaunchEnvironment {
        LaunchEnvironment(
            isRunningUITests: { isRunningUITests },
            shouldHoldLaunch: { shouldHoldLaunch },
            isFirstLaunchOfBuild: { isFirstLaunchOfBuild },
            forcedLaunchStatic: forcedLaunchStatic,
            persistLaunched: persistLaunched,
            safetyTimeout: safetyTimeout
        )
    }

    func test_markReady_flipsAppReadyImmediately_doesNotDismissOverlay() {
        let coordinator = LaunchCoordinator(env: makeEnv())
        XCTAssertFalse(coordinator.appReady, "Pre-condition: data not ready yet")
        XCTAssertFalse(coordinator.overlayDismissed, "Pre-condition: overlay still shown")

        coordinator.markReady(.today)

        XCTAssertTrue(coordinator.appReady,
                      "Owner directive: appReady is the DATA-ready flag — markReady flips it immediately with no " +
                          "min-display deferral (the dwell is now governed by the view completing its revolution chain). " +
                          "Spec source: owner correction message + LaunchCoordinator.markReady `appReady = true`.")
        XCTAssertFalse(coordinator.overlayDismissed,
                       "Owner directive: markReady (data ready) must NOT dismiss the overlay. The overlay is dismissed by the " +
                           "VIEW once the ring docks at the storyboard pose (full-revolution boundary). The two signals are " +
                           "decoupled. Spec source: owner correction message — `dismissOverlay()` is what the view calls.")
    }

    func test_markReady_calledTwice_isIdempotent_secondCallDoesNotReflip() {
        let coordinator = LaunchCoordinator(env: makeEnv())

        coordinator.markReady(.onboarding)
        XCTAssertTrue(coordinator.appReady, "Pre-condition: first markReady flips appReady")

        coordinator.markReady(.today)

        XCTAssertTrue(coordinator.appReady,
                      "LaunchCoordinator: once appReady is true, a second markReady is a no-op (the `guard !appReady` " +
                          "returns early). Spec source: LaunchCoordinator.markReady idempotency guard.")
    }

    func test_markReady_uiTestMode_flipsAppReadyImmediately() {
        let coordinator = LaunchCoordinator(env: makeEnv(isRunningUITests: true))

        coordinator.markReady(.today)

        XCTAssertTrue(coordinator.appReady,
                      "CLAUDE.md §12.6 (--disable-animations / UI-test mode): the first real-signal markReady flips appReady. " +
                          "Spec source: LaunchCoordinator.markReady — no min-display branch remains.")
    }

    func test_markReady_holdLaunchTestMode_isSuppressed_bothFlagsStayFalse() {
        let coordinator = LaunchCoordinator(env: makeEnv(shouldHoldLaunch: true))

        coordinator.markReady(.today)

        XCTAssertFalse(coordinator.appReady,
                       "CLAUDE.md §12.6 (--hold-launch test mode): markReady is suppressed so a UI test can assert the launch " +
                           "overlay stays on screen. Spec source: LaunchCoordinator.markReady leading guard " +
                           "`if env.shouldHoldLaunch() { return }`.")
        XCTAssertFalse(coordinator.overlayDismissed,
                       "CLAUDE.md §12.6 (--hold-launch test mode): the overlay stays pinned. Spec source: same guard.")
    }

    func test_dismissOverlay_setsOverlayDismissed() {
        let coordinator = LaunchCoordinator(env: makeEnv())
        XCTAssertFalse(coordinator.overlayDismissed, "Pre-condition: overlay shown")

        coordinator.dismissOverlay()

        XCTAssertTrue(coordinator.overlayDismissed,
                      "Owner directive: dismissOverlay() is what the VIEW calls once the ring has docked at the storyboard pose. " +
                          "Spec source: owner correction message + LaunchCoordinator.dismissOverlay `overlayDismissed = true`.")
    }

    func test_dismissOverlay_isIdempotent() {
        let coordinator = LaunchCoordinator(env: makeEnv())

        coordinator.dismissOverlay()
        XCTAssertTrue(coordinator.overlayDismissed, "Pre-condition: first dismiss set the flag")

        coordinator.dismissOverlay()

        XCTAssertTrue(coordinator.overlayDismissed,
                      "Owner directive: dismissOverlay() is idempotent — a second call is a no-op (`guard !overlayDismissed`). " +
                          "The overlay is dismissed exactly once. Spec source: owner correction message — " +
                          "`an idempotent @MainActor func dismissOverlay()`.")
    }

    func test_runSafetyTimeout_forceDismissesOverlayAndAppReady_whenNotAlreadyDismissed() async {
        let coordinator = LaunchCoordinator(env: makeEnv(safetyTimeout: .milliseconds(20)))
        XCTAssertFalse(coordinator.appReady, "Pre-condition: no markReady fired")
        XCTAssertFalse(coordinator.overlayDismissed, "Pre-condition: overlay shown")

        await coordinator.runSafetyTimeout()

        XCTAssertTrue(coordinator.overlayDismissed,
                      "Owner directive: the safety timeout (6s in production) force-exits by setting overlayDismissed so a " +
                          "wedged spin chain can't trap the user on the launch screen. Spec source: owner correction message — " +
                          "`FORCE-exit by setting appReady = true AND overlayDismissed = true if not already dismissed`. " +
                          "The test injects 20ms for determinism.")
        XCTAssertTrue(coordinator.appReady,
                      "Owner directive: the safety timeout also force-sets appReady. Spec source: same — both flags forced.")
    }

    func test_runSafetyTimeout_holdLaunchTestMode_doesNotForceDismiss() async {
        let coordinator = LaunchCoordinator(env: makeEnv(shouldHoldLaunch: true, safetyTimeout: .milliseconds(20)))

        await coordinator.runSafetyTimeout()

        XCTAssertFalse(coordinator.overlayDismissed,
                       "CLAUDE.md §12.6 (--hold-launch test mode): the safety timeout is disabled so the overlay stays pinned " +
                           "for the UI test. Spec source: runSafetyTimeout leading guard `if env.shouldHoldLaunch() { return }`.")
    }

    func test_runSafetyTimeout_afterAlreadyDismissed_isNoOp() async {
        let coordinator = LaunchCoordinator(env: makeEnv(safetyTimeout: .milliseconds(20)))
        coordinator.markReady(.today)
        coordinator.dismissOverlay()
        XCTAssertTrue(coordinator.overlayDismissed, "Pre-condition: overlay already dismissed via the normal path")

        await coordinator.runSafetyTimeout()

        XCTAssertTrue(coordinator.overlayDismissed,
                      "Owner directive: runSafetyTimeout's `guard !overlayDismissed else { return }` means once the normal " +
                          "dock-then-dismiss path already dismissed the overlay, the timeout is a no-op. Spec source: owner " +
                          "correction message — `if not already dismissed`.")
    }

    func test_live_safetyTimeoutIsSixSeconds_matchesSpec() {
        XCTAssertEqual(LaunchEnvironment.live.safetyTimeout, .seconds(6),
                       "LaunchCoordinator production safety timeout is 6 seconds — the documented force-exit ceiling. " +
                           "Spec source: LaunchEnvironment.live `safetyTimeout: .seconds(6)` + owner correction message " +
                           "`after the existing 6s, FORCE-exit`.")
    }

    func test_init_firstLaunchOfBuild_reportsTrue_whenEnvReportsFirstLaunch() {
        let coordinator = LaunchCoordinator(env: makeEnv(isFirstLaunchOfBuild: true))

        XCTAssertTrue(coordinator.isFirstLaunchOfBuild,
                      "Owner directive: a new-binary launch renders the overlay STATICALLY. The coordinator " +
                          "reflects env.isFirstLaunchOfBuild() outside UI-test mode. Spec source: LaunchCoordinator.init " +
                          "`isFirstLaunchOfBuild = env.isFirstLaunchOfBuild()`. Catches: bool propagation inversion.")
    }

    func test_init_firstLaunchOfBuild_reportsFalse_whenEnvReportsNotFirstLaunch() {
        let coordinator = LaunchCoordinator(env: makeEnv(isFirstLaunchOfBuild: false))

        XCTAssertFalse(coordinator.isFirstLaunchOfBuild,
                       "Owner directive: a normal relaunch of a known binary plays the full animation. " +
                           "Spec source: LaunchCoordinator.init `isFirstLaunchOfBuild = env.isFirstLaunchOfBuild()` " +
                           "with env reporting false. Catches: coordinator always returning true.")
    }

    func test_init_uiTestMode_forcesFirstLaunchOfBuildFalse_evenWhenEnvReportsFirstLaunch() {
        let coordinator = LaunchCoordinator(env: makeEnv(isRunningUITests: true, isFirstLaunchOfBuild: true))

        XCTAssertFalse(coordinator.isFirstLaunchOfBuild,
                       "Owner directive: in UI-test mode the static-first-launch branch is forced OFF — " +
                           "UITests manage their own animation-disable via shouldDisableAnimations. Spec source: " +
                           "LaunchCoordinator.init UI-test branch sets `isFirstLaunchOfBuild = false` before reading env. " +
                           "Catches: missing UITest guard that would propagate env value.")
    }

    func test_init_forcedLaunchStaticTrue_overridesEnvDetection_evenWhenEnvReportsNotFirstLaunch() {
        let forceStatic: @Sendable () -> Bool? = { true }
        let coordinator = LaunchCoordinator(env: makeEnv(isFirstLaunchOfBuild: false, forcedLaunchStatic: forceStatic))

        XCTAssertTrue(coordinator.isFirstLaunchOfBuild,
                      "Dev override: -ForceLaunchStatic forces the STATIC launch (isFirstLaunchOfBuild == true) and takes " +
                          "precedence over the automatic UUID detection, even when env.isFirstLaunchOfBuild() reports false. " +
                          "Spec source: LaunchCoordinator.init override-then-detection branch. " +
                          "Catches: force override being ignored, falling through to env detection.")
    }

    func test_init_forcedLaunchStaticFalse_overridesEnvDetection_evenWhenEnvReportsFirstLaunch() {
        let forceAnimated: @Sendable () -> Bool? = { false }
        let coordinator = LaunchCoordinator(env: makeEnv(isFirstLaunchOfBuild: true, forcedLaunchStatic: forceAnimated))

        XCTAssertFalse(coordinator.isFirstLaunchOfBuild,
                       "Dev override: -ForceLaunchAnimated forces the ANIMATED launch (isFirstLaunchOfBuild == false) and takes " +
                           "precedence over the automatic UUID detection, even when env.isFirstLaunchOfBuild() reports true. " +
                           "Spec source: LaunchCoordinator.init override-then-detection branch. " +
                           "Catches: false override being ignored, env value winning instead.")
    }

    func test_init_forcedLaunchStaticNil_fallsThroughToEnvDetection() {
        let noOverride: @Sendable () -> Bool? = { nil }
        let coordinatorFirst = LaunchCoordinator(env: makeEnv(isFirstLaunchOfBuild: true, forcedLaunchStatic: noOverride))
        let coordinatorRelaunch = LaunchCoordinator(env: makeEnv(isFirstLaunchOfBuild: false, forcedLaunchStatic: noOverride))

        XCTAssertTrue(coordinatorFirst.isFirstLaunchOfBuild,
                      "Dev override: with neither force arg present (nil), the coordinator falls through to env.isFirstLaunchOfBuild(). " +
                          "Spec source: LaunchCoordinator.init nil-coalescing fallthrough. " +
                          "Catches: nil override not falling through, coordinator always returning false.")
        XCTAssertFalse(coordinatorRelaunch.isFirstLaunchOfBuild,
                       "Dev override: nil override falls through to env detection — here a known-binary relaunch. " +
                           "Spec source: LaunchCoordinator.init nil-coalescing fallthrough. " +
                           "Catches: nil override not falling through, coordinator always returning true.")
    }

    func test_init_uiTestMode_forcesFirstLaunchOfBuildFalse_evenWhenForcedLaunchStaticTrue() {
        let forceStatic: @Sendable () -> Bool? = { true }
        let coordinator = LaunchCoordinator(env: makeEnv(isRunningUITests: true, forcedLaunchStatic: forceStatic))

        XCTAssertFalse(coordinator.isFirstLaunchOfBuild,
                       "Dev override: the UI-test branch runs FIRST and forces isFirstLaunchOfBuild == false regardless of any " +
                           "-ForceLaunchStatic override. UITests own their own animation control. Spec source: " +
                           "LaunchCoordinator.init UI-test branch precedes the forced-override branch. " +
                           "Catches: force-static override winning over the UITest guard.")
    }

    func test_markReady_persistsLaunchedExactlyOnce() {
        let counter = OSAllocatedUnfairLock(initialState: 0)
        let persist: @Sendable () -> Void = { counter.withLock { $0 += 1 } }
        let coordinator = LaunchCoordinator(env: makeEnv(persistLaunched: persist))

        coordinator.markReady(.today)
        coordinator.markReady(.today)

        XCTAssertEqual(counter.withLock { $0 }, 1,
                       "Owner directive: markReady persists the build signature exactly once via a latched " +
                           "persistLaunchedIfNeeded(); the second markReady is short-circuited by the `guard !appReady`. " +
                           "Spec source: LaunchCoordinator.markReady + persistLaunchedIfNeeded `guard !launchPersisted`. " +
                           "Catches: persist called 0 times (never stored) or 2+ times (double-persist).")
    }

    func test_markReady_holdLaunchTestMode_doesNotPersist() {
        let counter = OSAllocatedUnfairLock(initialState: 0)
        let persist: @Sendable () -> Void = { counter.withLock { $0 += 1 } }
        let coordinator = LaunchCoordinator(env: makeEnv(shouldHoldLaunch: true, persistLaunched: persist))

        coordinator.markReady(.today)

        XCTAssertEqual(counter.withLock { $0 }, 0,
                       "Owner directive: persistLaunchedIfNeeded() runs AFTER the shouldHoldLaunch guard, so a " +
                           "suppressed markReady never persists. Spec source: LaunchCoordinator.markReady leading " +
                           "`if env.shouldHoldLaunch() { return }` precedes persistLaunchedIfNeeded(). " +
                           "Catches: persist being called before the hold-launch guard check.")
    }

    func test_markReady_afterAlreadyReady_doesNotPersistAgain() {
        let counter = OSAllocatedUnfairLock(initialState: 0)
        let persist: @Sendable () -> Void = { counter.withLock { $0 += 1 } }
        let coordinator = LaunchCoordinator(env: makeEnv(persistLaunched: persist))
        coordinator.markReady(.today)
        XCTAssertEqual(counter.withLock { $0 }, 1, "Pre-condition: first markReady persisted once")

        coordinator.markReady(.welcome)

        XCTAssertEqual(counter.withLock { $0 }, 1,
                       "Owner directive: persistLaunchedIfNeeded() runs AFTER the `guard !appReady`, so once " +
                           "appReady is true a second markReady never persists. Spec source: LaunchCoordinator.markReady " +
                           "ordering — `guard !appReady` precedes persistLaunchedIfNeeded(). " +
                           "Catches: guard not blocking the second persist call.")
    }

    func test_markReady_prefetch_flipsAppReady() {
        let coordinator = LaunchCoordinator(env: makeEnv())
        XCTAssertFalse(coordinator.appReady, "Pre-condition: data not ready yet")

        coordinator.markReady(.prefetch)

        XCTAssertTrue(
            coordinator.appReady,
            "ReadyReason.prefetch contract: markReady(.prefetch) flips appReady = true exactly as any other reason does. " +
                "LaunchPrefetcher fires this reason once all six sources are ready. " +
                "Spec source: task contract item 3 — ReadyReason.prefetch + LaunchCoordinator.markReady idempotency."
        )
    }

    func test_markReady_prefetch_isIdempotent_secondCallIgnored() {
        let coordinator = LaunchCoordinator(env: makeEnv())

        coordinator.markReady(.prefetch)
        XCTAssertTrue(coordinator.appReady, "Pre-condition: first markReady(.prefetch) flipped appReady")

        coordinator.markReady(.prefetch)

        XCTAssertTrue(
            coordinator.appReady,
            "ReadyReason.prefetch idempotency: a second markReady(.prefetch) is silently ignored by the " +
                "`guard !appReady` guard. appReady stays true and no state mutation occurs. " +
                "Spec source: task contract item 3 — `second call ignored`, consistent with other ReadyReason cases."
        )
    }
}
