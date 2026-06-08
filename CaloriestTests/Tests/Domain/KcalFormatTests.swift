import XCTest
@testable import Caloriest

@MainActor
final class KcalFormatTests: BaseTestCase {

    func test_plain_int_1234_hasNoThousandsSeparator() {
        XCTAssertEqual(KcalFormat.plain(1234), "1234")
    }

    func test_plain_int_zero_isZeroString() {
        XCTAssertEqual(KcalFormat.plain(0), "0")
    }

    func test_plain_int_oneMillion_hasNoGroupingMarks() {
        XCTAssertEqual(KcalFormat.plain(1_000_000), "1000000")
    }

    func test_plain_int_negative_keepsMinusOnly() {
        XCTAssertEqual(KcalFormat.plain(-50), "-50")
    }

    func test_rounded_half_matchesFoundationToNearestOrAwayFromZero() {
        XCTAssertEqual(KcalFormat.rounded(1234.5), 1235)
        XCTAssertEqual(KcalFormat.rounded(1234.4), 1234)
        XCTAssertEqual(KcalFormat.rounded(1234.6), 1235)
    }

    func test_rounded_exactInteger_isUnchanged() {
        XCTAssertEqual(KcalFormat.rounded(2000.0), 2000)
    }

    func test_plain_double_1233point7_roundsThenFormatsWithoutSeparator() {
        XCTAssertEqual(KcalFormat.plain(1233.7), "1234")
    }

    func test_plain_double_underOneThousand_isPlainDigits() {
        XCTAssertEqual(KcalFormat.plain(842.0), "842")
    }

    func test_grams_2point4_roundsDown() {
        XCTAssertEqual(MacroFormat.grams(2.4), 2)
    }

    func test_grams_2point6_roundsUp() {
        XCTAssertEqual(MacroFormat.grams(2.6), 3)
    }

    func test_grams_nil_isZero() {
        XCTAssertEqual(MacroFormat.grams(nil), 0)
    }

    func test_grams_optionalValue_roundsLikeNonOptional() {
        XCTAssertEqual(MacroFormat.grams(Double?.some(149.5)), 150)
    }

    func test_unitShort_liquidTrue_returnsMl_perKcalFormatSpec() {
        XCTAssertEqual(
            MacroFormat.unitShort(isLiquid: true),
            "ml",
            "CLAUDE.md §6 + isLiquid feature spec: MacroFormat.unitShort(isLiquid:true) must return 'ml'. " +
                "Spec source: KcalFormat.swift MacroFormat.unitShort: 'isLiquid ? \"ml\" : \"g\"'. " +
                "Catches: flipping return branches (true→'g', false→'ml')"
        )
    }

    func test_unitShort_liquidFalse_returnsG_perKcalFormatSpec() {
        XCTAssertEqual(
            MacroFormat.unitShort(isLiquid: false),
            "g",
            "CLAUDE.md §6 + isLiquid feature spec: MacroFormat.unitShort(isLiquid:false) must return 'g'. " +
                "Spec source: KcalFormat.swift MacroFormat.unitShort: 'isLiquid ? \"ml\" : \"g\"'. " +
                "Catches: treating solid as liquid (wrong branch)"
        )
    }

    func test_unitLong_liquidTrue_returnsMilliliters_perKcalFormatSpec() {
        XCTAssertEqual(
            MacroFormat.unitLong(isLiquid: true),
            "milliliters",
            "CLAUDE.md §6 + isLiquid feature spec: MacroFormat.unitLong(isLiquid:true) must return 'milliliters'. " +
                "Spec source: KcalFormat.swift MacroFormat.unitLong: 'isLiquid ? \"milliliters\" : \"grams\"'. " +
                "Catches: returning 'grams' for liquid, or returning short form 'ml' instead of long form"
        )
    }

    func test_unitLong_liquidFalse_returnsGrams_perKcalFormatSpec() {
        XCTAssertEqual(
            MacroFormat.unitLong(isLiquid: false),
            "grams",
            "CLAUDE.md §6 + isLiquid feature spec: MacroFormat.unitLong(isLiquid:false) must return 'grams'. " +
                "Spec source: KcalFormat.swift MacroFormat.unitLong: 'isLiquid ? \"milliliters\" : \"grams\"'. " +
                "Catches: returning 'milliliters' for solid, or returning short form 'g' instead of long form"
        )
    }

    func test_unitShort_andUnitLong_areDistinct_perKcalFormatSpec() {
        XCTAssertNotEqual(
            MacroFormat.unitShort(isLiquid: true),
            MacroFormat.unitLong(isLiquid: true),
            "isLiquid feature spec: short and long forms for liquid must differ ('ml' vs 'milliliters'). " +
                "Catches: unitLong returning the short form"
        )
        XCTAssertNotEqual(
            MacroFormat.unitShort(isLiquid: false),
            MacroFormat.unitLong(isLiquid: false),
            "isLiquid feature spec: short and long forms for solid must differ ('g' vs 'grams'). " +
                "Catches: unitLong returning the short form"
        )
    }
}
