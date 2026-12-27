import XCTest
@testable import Caloriest

@MainActor
final class WheelColumnTests: BaseTestCase {

    private let wrapping = WheelColumn(titles: (0...9).map { String($0) }, width: 40, turns: 20)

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
