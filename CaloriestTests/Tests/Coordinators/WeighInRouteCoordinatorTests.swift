import XCTest
@testable import Caloriest

@MainActor
final class WeighInRouteCoordinatorTests: BaseTestCase {

    private let route = WeighInRouteCoordinator()

    func test_reminderTappedOverTheMeasurements_waitsForThem_andThenOpens() async {
        route.openedMeasurementsDay = .today()
        route.openedMeasurement = .waist
        route.isMeasuring = true

        route.request()
        await route.openRequested(isAppShown: true) { 80 }

        XCTAssertNil(route.weighIn)
        XCTAssertEqual(route.openedMeasurementsDay, .today(), "The page carries the sheet: closing it loses what was typed.")
        XCTAssertEqual(route.openedMeasurement, .waist)

        route.isMeasuring = false
        await route.openRequested(isAppShown: true) { 80 }

        XCTAssertNil(route.openedMeasurementsDay)
        XCTAssertNil(route.openedMeasurement, "Left behind, it would open over the next day at once.")
        XCTAssertEqual(route.weighIn?.value.parsedKg, 80)
    }

    func test_measurementsOpenedJustAfterTheReminder_areNotCoveredByTheWeighIn() async {
        route.request()
        let opening = Task { await route.openRequested(isAppShown: true) { 80 } }
        await pollUntil { !route.isRequested }
        route.isMeasuring = true
        await opening.value
        XCTAssertNil(route.weighIn)

        route.isMeasuring = false
        await route.openRequested(isAppShown: true) { 80 }

        XCTAssertEqual(route.weighIn?.value.parsedKg, 80)
    }
}
