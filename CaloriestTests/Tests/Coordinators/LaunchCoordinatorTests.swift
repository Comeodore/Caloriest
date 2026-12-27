import XCTest
@testable import Caloriest

@MainActor
final class LaunchCoordinatorTests: BaseTestCase {

    private func makeEnv(safetyTimeout: Duration = .seconds(6)) -> LaunchEnvironment {
        LaunchEnvironment(isFirstLaunchOfBuild: { false }, persistLaunched: {}, safetyTimeout: safetyTimeout)
    }

    func test_launchScreenThatHangs_isLeftAfterTheSafetyTimeout() async {
        let coordinator = LaunchCoordinator(env: makeEnv(safetyTimeout: .milliseconds(20)))
        XCTAssertFalse(coordinator.appReady, "Pre-condition: no markReady fired")
        XCTAssertFalse(coordinator.overlayDismissed, "Pre-condition: overlay shown")

        await coordinator.runSafetyTimeout()

        XCTAssertTrue(coordinator.overlayDismissed,
                      "The safety timeout (6s in production) force-exits by setting " +
                          "overlayDismissed so a wedged spin chain can't trap the user on the launch screen. The " +
                          "test injects 20ms for determinism.")
        XCTAssertTrue(coordinator.appReady,
                      "The safety timeout also force-sets appReady.")
    }

    private func makeRing(id: UUID = UUID(), x: CGFloat = 100) -> LaunchLanding.Ring {
        LaunchLanding.Ring(id: id, center: CGPoint(x: x, y: 200), face: .mark(.mark))
    }

    private func makeAwaitingCoordinator(on screen: UUID = UUID()) -> LaunchCoordinator {
        let coordinator = LaunchCoordinator(env: makeEnv())
        coordinator.openForLanding(on: screen)
        coordinator.awaitLanding()
        return coordinator
    }

    func test_landing_aRingIsRefused_unlessALandingIsAwaited() {
        let coordinator = LaunchCoordinator(env: makeEnv())

        coordinator.land(on: makeRing())
        XCTAssertEqual(coordinator.landing, .none)

        coordinator.openForLanding(on: UUID())
        coordinator.land(on: makeRing())
        XCTAssertEqual(coordinator.landing, .none)
    }

    func test_landing_theSameRingReportedAgain_updatesItsPlace() {
        let coordinator = makeAwaitingCoordinator()
        let id = UUID()
        let moved = makeRing(id: id, x: 140)

        coordinator.land(on: makeRing(id: id, x: 100))
        coordinator.land(on: moved)

        XCTAssertEqual(coordinator.landing, .landing(moved))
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

    func test_launchScreenLeft_anEarlierScreen_leavesTheLandingAndTheHeldMarkOfTheNextOne() {
        let first = UUID()
        let second = UUID()
        let coordinator = LaunchCoordinator(env: makeEnv())
        coordinator.openForLanding(on: first)
        coordinator.openForLanding(on: second)
        coordinator.awaitLanding()
        coordinator.markIsHeld = true

        coordinator.launchScreenLeft(first)
        XCTAssertEqual(coordinator.landing, .awaited)
        XCTAssertTrue(coordinator.markIsHeld)

        coordinator.launchScreenLeft(second)
        XCTAssertEqual(coordinator.landing, .none)
        XCTAssertFalse(coordinator.markIsHeld)
    }

    func test_launchScreenLeft_beforeTheLandingIsAwaited_refusesALateDiary() {
        let screen = UUID()
        let coordinator = LaunchCoordinator(env: makeEnv())
        coordinator.openForLanding(on: screen)

        coordinator.launchScreenLeft(screen)
        coordinator.awaitLanding()

        XCTAssertEqual(coordinator.landing, .none)
    }
}
