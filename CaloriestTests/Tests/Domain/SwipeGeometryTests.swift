import XCTest
@testable import Caloriest

@MainActor
final class SwipeGeometryTests: BaseTestCase {

    private static let width: CGFloat = 400

    private func release(
        _ travel: CGFloat, speed: CGFloat = 0, width: CGFloat = SwipeGeometryTests.width, isOpen: Bool = false
    ) -> SwipeGeometry.Release {
        SwipeGeometry.release(travel: travel, speed: speed, width: width, isOpen: isOpen)
    }

    func test_button_isAPillOf68_withEightOnBothSides_inARowOpenedBy84() {
        XCTAssertEqual(SwipeGeometry.openWidth, 84)
        XCTAssertEqual(SwipeGeometry.buttonMargin, 8)
        XCTAssertEqual(SwipeGeometry.buttonWidth(forOffset: -84), 68)
    }

    func test_button_isAbsentUpTo44_andWholeAt84() {
        for offset: CGFloat in [0, -20, -44] {
            XCTAssertEqual(SwipeGeometry.buttonScale(forOffset: offset), 0, "\(offset)")
            XCTAssertEqual(SwipeGeometry.buttonOpacity(forOffset: offset), 0, "\(offset)")
        }
        XCTAssertGreaterThan(SwipeGeometry.buttonScale(forOffset: -45), 0)
        XCTAssertGreaterThan(SwipeGeometry.buttonOpacity(forOffset: -45), 0)
        XCTAssertLessThan(SwipeGeometry.buttonScale(forOffset: -83), 1)
        for offset: CGFloat in [-84, -200] {
            XCTAssertEqual(SwipeGeometry.buttonScale(forOffset: offset), 1, "\(offset)")
            XCTAssertEqual(SwipeGeometry.buttonOpacity(forOffset: offset), 1, "\(offset)")
        }
    }

    func test_button_fillsTheUncoveredWidth_whenTheRowGoesFurther() {
        XCTAssertEqual(SwipeGeometry.buttonWidth(forOffset: -200), 184)
    }

    func test_fingerTravelFromRest_opensAfter28_andNotAt26() {
        XCTAssertEqual(release(SwipeGeometry.travel(from: 300, to: 272)), .open)
        XCTAssertEqual(release(SwipeGeometry.travel(from: 300, to: 274)), .close)
        XCTAssertEqual(SwipeGeometry.travel(from: 300, to: 291), 0)
        XCTAssertEqual(SwipeGeometry.travel(from: 300, to: 309), 0)
    }

    func test_slowRelease_isDecidedBySeventeenPoints_bothWays() {
        XCTAssertEqual(release(-17), .open)
        XCTAssertEqual(release(-16), .close)
        XCTAssertEqual(release(17, isOpen: true), .close)
        XCTAssertEqual(release(16, isOpen: true), .open)
    }

    func test_flick_isDecidedBy500PointsASecond_bothWays() {
        XCTAssertEqual(release(0, speed: -500), .open)
        XCTAssertEqual(release(0, speed: -499), .close)
        XCTAssertEqual(release(-100, speed: 500), .close)
        XCTAssertEqual(release(-100, speed: 499), .open)
        XCTAssertEqual(release(0, speed: 500, isOpen: true), .close)
        XCTAssertEqual(release(0, speed: 499, isOpen: true), .open)
    }

    func test_fullSwipe_deletesFrom70PercentOfTheWidth() {
        XCTAssertEqual(release(-280), .delete)
        XCTAssertEqual(release(-279), .open)
        XCTAssertEqual(release(-196, isOpen: true), .delete, "84 of an open row count too")
        XCTAssertEqual(release(-195, isOpen: true), .open)
        XCTAssertEqual(release(-210, width: 300), .delete)
        XCTAssertEqual(release(-209, width: 300), .open)
    }

    func test_fullSwipe_stillMovingAt2000PointsASecond_onlyOpens() {
        XCTAssertEqual(release(-300, speed: -2000), .open)
        XCTAssertEqual(release(-400, speed: -9000), .open)
        XCTAssertEqual(release(-300, speed: -1999), .delete)
    }

    func test_row_followsTheFinger_andMoreSlowlyPastTheLine() {
        XCTAssertEqual(SwipeGeometry.follow(finger: -100, width: Self.width), -100)
        XCTAssertEqual(SwipeGeometry.follow(finger: -280, width: Self.width), -280, accuracy: 0.001)
        let past = SwipeGeometry.follow(finger: -330, width: Self.width)
        XCTAssertLessThan(past, -280)
        XCTAssertGreaterThan(past, -330)
    }

    func test_closedRow_doesNotGoToTheRight() {
        XCTAssertEqual(SwipeGeometry.finger(travel: 40, isOpen: false), 0)
        XCTAssertEqual(SwipeGeometry.finger(travel: 200, isOpen: true), 0)
        XCTAssertEqual(SwipeGeometry.finger(travel: 40, isOpen: true), -44)
    }

    func test_beforeTheWidthIsKnown_nothingIsDeleted() {
        XCTAssertEqual(release(-300, width: 0), .open)
    }
}
