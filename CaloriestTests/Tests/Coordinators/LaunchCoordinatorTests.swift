import os
import XCTest
@testable import Caloriest

@MainActor
final class LaunchCoordinatorTests: BaseTestCase {

    private func makeEnv(
        persistLaunched: @escaping @Sendable () -> Void = {},
        safetyTimeout: Duration = .seconds(6)
    ) -> LaunchEnvironment {
        LaunchEnvironment(
            isFirstLaunchOfBuild: { false },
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

    func test_dismissOverlay_setsOverlayDismissed() {
        let coordinator = LaunchCoordinator(env: makeEnv())
        XCTAssertFalse(coordinator.overlayDismissed, "Pre-condition: overlay shown")

        coordinator.dismissOverlay()

        XCTAssertTrue(coordinator.overlayDismissed,
                      "Owner directive: dismissOverlay() is what the VIEW calls once the ring has docked at the storyboard pose. " +
                          "Spec source: owner correction message + LaunchCoordinator.dismissOverlay `overlayDismissed = true`.")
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

    private func makeRing(id: UUID = UUID(), x: CGFloat = 100) -> LaunchLanding.Ring {
        LaunchLanding.Ring(id: id, center: CGPoint(x: x, y: 200), face: .mark(.mark))
    }

    private func makeAwaitingCoordinator(
        on screen: UUID = UUID(),
        safetyTimeout: Duration = .seconds(6)
    ) -> LaunchCoordinator {
        let coordinator = LaunchCoordinator(env: makeEnv(safetyTimeout: safetyTimeout))
        coordinator.openForLanding(on: screen)
        coordinator.awaitLanding()
        return coordinator
    }

    func test_landing_isOnlyAwaited_onceTheLaunchScreenHasOpenedIt() {
        let coordinator = LaunchCoordinator(env: makeEnv())
        XCTAssertEqual(coordinator.landing, .none)

        coordinator.awaitLanding()
        XCTAssertEqual(coordinator.landing, .none, "no launch screen")

        coordinator.openForLanding(on: UUID())
        XCTAssertEqual(coordinator.landing, .none, "opening alone awaits nothing")

        coordinator.awaitLanding()
        XCTAssertEqual(coordinator.landing, .awaited)
        XCTAssertNil(coordinator.landing.ring)
    }

    func test_landing_aRingIsRefused_unlessALandingIsAwaited() {
        let coordinator = LaunchCoordinator(env: makeEnv())

        coordinator.land(on: makeRing())
        XCTAssertEqual(coordinator.landing, .none)

        coordinator.openForLanding(on: UUID())
        coordinator.land(on: makeRing())
        XCTAssertEqual(coordinator.landing, .none)
    }

    func test_landing_anAwaitedRing_isLandedOn() {
        let coordinator = makeAwaitingCoordinator()
        let ring = makeRing()

        coordinator.land(on: ring)

        XCTAssertEqual(coordinator.landing, .landing(ring))
        XCTAssertEqual(coordinator.landing.ring, ring)
    }

    func test_landing_theSameRingReportedAgain_updatesItsPlace() {
        let coordinator = makeAwaitingCoordinator()
        let id = UUID()
        let moved = makeRing(id: id, x: 140)

        coordinator.land(on: makeRing(id: id, x: 100))
        coordinator.land(on: moved)

        XCTAssertEqual(coordinator.landing, .landing(moved))
    }

    func test_landing_anotherRing_endsTheLanding() {
        let coordinator = makeAwaitingCoordinator()

        coordinator.land(on: makeRing())
        coordinator.land(on: makeRing())
        XCTAssertEqual(coordinator.landing, .none)

        coordinator.land(on: makeRing())
        XCTAssertEqual(coordinator.landing, .none)
    }

    func test_landing_afterItsEnd_aLateDiaryIsRefused() {
        let coordinator = makeAwaitingCoordinator()
        coordinator.land(on: makeRing())

        coordinator.endLanding()
        XCTAssertEqual(coordinator.landing, .none)

        coordinator.awaitLanding()
        coordinator.land(on: makeRing())
        XCTAssertEqual(coordinator.landing, .none)
    }

    func test_landing_endedBeforeItWasAwaited_isRefusedToo() {
        let coordinator = LaunchCoordinator(env: makeEnv())
        coordinator.openForLanding(on: UUID())

        coordinator.endLanding()
        coordinator.awaitLanding()

        XCTAssertEqual(coordinator.landing, .none)
    }

    func test_landing_amendedSpec_aFinishedOne_cannotBeReopenedByTheSameLaunchScreen() {
        let screen = UUID()
        let coordinator = makeAwaitingCoordinator(on: screen)
        coordinator.endLanding()

        coordinator.openForLanding(on: screen)
        coordinator.awaitLanding()

        XCTAssertEqual(coordinator.landing, .none)
    }

    func test_landing_amendedSpec_aFinishedOne_isFollowedByOneOfANewLaunchScreen() {
        let coordinator = makeAwaitingCoordinator()
        coordinator.land(on: makeRing())
        coordinator.endLanding()
        let ring = makeRing()

        coordinator.openForLanding(on: UUID())
        coordinator.awaitLanding()
        coordinator.land(on: ring)

        XCTAssertEqual(coordinator.landing, .landing(ring))
    }

    func test_landing_anEarlierLaunchScreen_cannotOpenAgainAfterANewerOne() {
        let first = UUID()
        let coordinator = makeAwaitingCoordinator(on: first)
        coordinator.endLanding()
        coordinator.openForLanding(on: UUID())
        coordinator.endLanding()

        coordinator.openForLanding(on: first)
        coordinator.awaitLanding()

        XCTAssertEqual(coordinator.landing, .none)
    }

    func test_landing_afterEveryExit_onlyANewLaunchScreenOpensTheNextOne() {
        let exits: [(name: String, leave: (LaunchCoordinator, UUID) -> Void)] = [
            ("end", { coordinator, _ in coordinator.endLanding() }),
            ("overlay dismissed", { coordinator, _ in coordinator.dismissOverlay() }),
            ("another ring", { coordinator, _ in coordinator.land(on: self.makeRing()) }),
            ("launch screen left", { coordinator, screen in coordinator.launchScreenLeft(screen) })
        ]
        for (name, leave) in exits {
            let screen = UUID()
            let coordinator = makeAwaitingCoordinator(on: screen)
            coordinator.land(on: makeRing())

            leave(coordinator, screen)
            XCTAssertEqual(coordinator.landing, .none, name)

            coordinator.openForLanding(on: screen)
            coordinator.awaitLanding()
            XCTAssertEqual(coordinator.landing, .none, name)

            coordinator.openForLanding(on: UUID())
            coordinator.awaitLanding()
            XCTAssertEqual(coordinator.landing, .awaited, name)
        }
    }

    func test_landing_awaitedTwice_staysAwaited() {
        let coordinator = makeAwaitingCoordinator()

        coordinator.awaitLanding()

        XCTAssertEqual(coordinator.landing, .awaited)
    }

    func test_landing_awaitedAgainInProgress_keepsItsRing() {
        let coordinator = makeAwaitingCoordinator()
        let ring = makeRing()
        coordinator.land(on: ring)

        coordinator.awaitLanding()

        XCTAssertEqual(coordinator.landing, .landing(ring))
    }

    func test_launchScreenLeft_anEarlierScreen_leavesTheLandingAndTheTurningOfTheNextOne() {
        let first = UUID()
        let second = UUID()
        let coordinator = LaunchCoordinator(env: makeEnv())
        coordinator.openForLanding(on: first)
        coordinator.openForLanding(on: second)
        coordinator.awaitLanding()
        coordinator.markIsTurning = true

        coordinator.launchScreenLeft(first)
        XCTAssertEqual(coordinator.landing, .awaited)
        XCTAssertTrue(coordinator.markIsTurning)

        coordinator.launchScreenLeft(second)
        XCTAssertEqual(coordinator.landing, .none)
        XCTAssertFalse(coordinator.markIsTurning)
    }

    func test_launchScreenLeft_beforeTheLandingIsAwaited_refusesALateDiary() {
        let screen = UUID()
        let coordinator = LaunchCoordinator(env: makeEnv())
        coordinator.openForLanding(on: screen)

        coordinator.launchScreenLeft(screen)
        coordinator.awaitLanding()

        XCTAssertEqual(coordinator.landing, .none)
    }

    func test_safetyTimeout_afterTheOverlayIsDismissed_leavesTheNextLandingAlone() async {
        let coordinator = LaunchCoordinator(env: makeEnv(safetyTimeout: .milliseconds(20)))
        coordinator.dismissOverlay()
        coordinator.openForLanding(on: UUID())
        coordinator.awaitLanding()

        await coordinator.runSafetyTimeout()

        XCTAssertEqual(coordinator.landing, .awaited)
    }

    func test_readyReason_isTheFirstOneForGood() {
        let coordinator = LaunchCoordinator(env: makeEnv())
        XCTAssertNil(coordinator.readyReason)

        coordinator.markReady(.welcome)
        XCTAssertEqual(coordinator.readyReason, .welcome)

        coordinator.markReady(.today)
        XCTAssertEqual(coordinator.readyReason, .welcome)
    }

    func test_readyReason_isNotChangedByTheSafetyTimeout() async {
        let waiting = LaunchCoordinator(env: makeEnv(safetyTimeout: .milliseconds(20)))
        let ready = LaunchCoordinator(env: makeEnv(safetyTimeout: .milliseconds(20)))
        ready.markReady(.onboarding)

        await waiting.runSafetyTimeout()
        await ready.runSafetyTimeout()

        XCTAssertTrue(waiting.appReady)
        XCTAssertNil(waiting.readyReason)
        XCTAssertEqual(ready.readyReason, .onboarding)
    }

    func test_landing_endedByAnotherRing_cannotBeAwaitedAgain() {
        let coordinator = makeAwaitingCoordinator()
        coordinator.land(on: makeRing())
        coordinator.land(on: makeRing())

        coordinator.awaitLanding()

        XCTAssertEqual(coordinator.landing, .none)
    }

    func test_landing_afterTheOverlayIsDismissed_cannotBeAwaited() {
        let coordinator = LaunchCoordinator(env: makeEnv())
        coordinator.openForLanding(on: UUID())

        coordinator.dismissOverlay()
        coordinator.awaitLanding()

        XCTAssertEqual(coordinator.landing, .none)
    }

    func test_landing_afterTheSafetyTimeout_aRingIsRefused() async {
        let coordinator = makeAwaitingCoordinator(safetyTimeout: .milliseconds(20))

        await coordinator.runSafetyTimeout()
        coordinator.land(on: makeRing())

        XCTAssertEqual(coordinator.landing, .none)
    }

    func test_markReady_neverAwaitsALandingByItself() {
        let reasons: [LaunchCoordinator.ReadyReason] = [
            .welcome, .onboarding, .waiting, .today, .prefetch, .safetyTimeout
        ]
        for reason in reasons {
            let coordinator = LaunchCoordinator(env: makeEnv())
            coordinator.openForLanding(on: UUID())

            coordinator.markReady(reason)
            coordinator.land(on: makeRing())

            XCTAssertEqual(coordinator.landing, .none, reason.rawValue)
        }
    }

    func test_markReady_afterTheSafetyTimeout_isIgnored() async {
        let coordinator = LaunchCoordinator(env: makeEnv(safetyTimeout: .milliseconds(20)))
        await coordinator.runSafetyTimeout()

        coordinator.markReady(.today)

        XCTAssertTrue(coordinator.appReady)
        XCTAssertNil(coordinator.readyReason)
    }
}
