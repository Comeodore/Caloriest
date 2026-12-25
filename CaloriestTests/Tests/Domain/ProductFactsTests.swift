import XCTest
@testable import Caloriest

@MainActor
final class ProductFactsTests: BaseTestCase {

    func test_packSize_isNamedAsAPack_andUnknownOneIsLeftOut() {
        XCTAssertEqual(ProductFacts.pack(350, isLiquid: false), "350\(nbsp)g pack")
        XCTAssertEqual(ProductFacts.pack(900, isLiquid: true), "900\(nbsp)ml pack")
        XCTAssertNil(ProductFacts.pack(nil, isLiquid: false))
        XCTAssertNil(ProductFacts.pack(0, isLiquid: false))
    }

    func test_serving_saysItsOwnCalories() {
        XCTAssertEqual(ProductFacts.serving(300, kcalPer100: 58, isLiquid: false), "Serving 300\(nbsp)g · 174\(nbsp)kcal")
        XCTAssertNil(ProductFacts.serving(nil, kcalPer100: 58, isLiquid: false))
    }

    func test_missingParts_leaveNoSeparator() {
        XCTAssertEqual(ProductFacts.joined("Fresh", nil, " "), "Fresh")
        XCTAssertNil(ProductFacts.joined(nil, ""))
    }
}
