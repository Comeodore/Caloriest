import XCTest
@testable import Caloriest

@MainActor
final class WheelColumnTests: BaseTestCase {

    private let plain = WheelColumn(titles: (0...9).map { String($0) }, width: 40)
    private let wrapping = WheelColumn(titles: (0...9).map { String($0) }, width: 40, turns: 20)

    func test_rowCount_isEveryValueOnce_orOncePerTurn() {
        XCTAssertEqual(plain.rowCount, 10)
        XCTAssertEqual(wrapping.rowCount, 200)
    }

    func test_position_inAPlainColumn_isTheRowItself() {
        for start in [nil, 0, 4, 9] {
            XCTAssertEqual((0...9).map { plain.position(of: $0, near: start) }, Array(0...9))
        }
    }

    func test_position_inAWrappingColumn_isTheNearestCopy() {
        XCTAssertEqual(wrapping.position(of: 0, near: 109), 110, "9 to 0 is one row forward")
        XCTAssertEqual(wrapping.position(of: 9, near: 100), 99, "0 to 9 is one row back")
        XCTAssertEqual(wrapping.position(of: 3, near: 103), 103, "already there")
        XCTAssertEqual(wrapping.position(of: 7, near: 103), 107)
        XCTAssertEqual(wrapping.position(of: 9, near: 103), 99)
    }

    func test_position_withoutAStart_isInTheMiddle() {
        for row in 0...9 {
            let position = wrapping.position(of: row)
            XCTAssertEqual(position % 10, row)
            XCTAssertTrue((90..<110).contains(position), "\(position)")
        }
    }

    func test_position_fiveRowsAwayBothWays_goesForward() {
        XCTAssertEqual(wrapping.position(of: 5, near: 100), 105)
        XCTAssertEqual(wrapping.position(of: 2, near: 107), 112)
    }

    func test_position_atTheEnds_staysInsideTheColumn() {
        XCTAssertEqual(wrapping.position(of: 9, near: 0), 9)
        XCTAssertEqual(wrapping.position(of: 0, near: 199), 190)
    }

    func test_position_fromEveryRow_isInside_showsTheValue_andIsNeverFurtherThanNeeded() {
        for start in 0..<200 {
            for row in 0...9 {
                let position = wrapping.position(of: row, near: start)
                let nearest = stride(from: row, to: 200, by: 10).map { abs($0 - start) }.min()
                XCTAssertTrue((0..<200).contains(position), "\(row) near \(start)")
                XCTAssertEqual(position % 10, row, "\(row) near \(start)")
                XCTAssertEqual(abs(position - start), nearest, "\(row) near \(start)")
            }
        }
    }
}
