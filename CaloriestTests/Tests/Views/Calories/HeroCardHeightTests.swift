import SwiftUI
import XCTest
@testable import Caloriest

@MainActor
final class HeroCardHeightTests: BaseTestCase {

    private let suite = "HeroCardHeightTests"

    override func tearDown() {
        UserDefaults.standard.removePersistentDomain(forName: suite)
        super.tearDown()
    }

    private func height(expanded: Bool) throws -> CGFloat {
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defaults.set(expanded, forKey: "heroDetailsExpanded")
        let card = HeroCard(
            totals: .zero,
            macroTotals: DailyMacroTotals.from(entries: []),
            goalKcal: 2250,
            goalMacros: MacroGrams(protein: 169, fat: 75, carbs: 225),
            goalPending: false
        )
        .defaultAppStorage(defaults)
        return UIHostingController(rootView: card).sizeThatFits(in: CGSize(width: 402, height: 1000)).height
    }

    func test_closedCard_isTheRingAndItsMargins() throws {
        XCTAssertEqual(try height(expanded: false), 128 + 2 * 20, accuracy: 0.5)
    }

    func test_cardThatOpensWithDetails_hasRoomForThem_fromTheFirstLayout() throws {
        XCTAssertGreaterThan(try height(expanded: true), 128 + 2 * 20 + 50)
    }
}
