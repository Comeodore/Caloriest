import XCTest
@testable import Caloriest

final class AmountStepTests: BaseTestCase {

    func test_more_goesToTheNextRoundTen() {
        let expected: [(Double, Double)] = [(237, 240), (240, 250), (10, 20), (99.5, 100), (12.5, 20)]
        for (grams, next) in expected {
            XCTAssertEqual(AmountStep.more.next(from: grams), next, "from \(grams)")
        }
    }

    func test_less_goesToThePreviousRoundTen() {
        let expected: [(Double, Double)] = [(237, 230), (240, 230), (20, 10), (12.5, 10), (100.5, 100)]
        for (grams, next) in expected {
            XCTAssertEqual(AmountStep.less.next(from: grams), next, "from \(grams)")
        }
    }

    func test_belowTen_goesByOne() {
        let more: [(Double, Double)] = [(1, 2), (9, 10), (2.5, 3), (9.5, 10)]
        for (grams, next) in more {
            XCTAssertEqual(AmountStep.more.next(from: grams), next, "from \(grams)")
        }
        let less: [(Double, Double)] = [(10, 9), (3, 2), (2.5, 2), (9.5, 9)]
        for (grams, next) in less {
            XCTAssertEqual(AmountStep.less.next(from: grams), next, "from \(grams)")
        }
    }
}
