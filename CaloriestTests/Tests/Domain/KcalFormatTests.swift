import XCTest
@testable import Caloriest

@MainActor
final class KcalFormatTests: BaseTestCase {

    private let group = Locale.current.groupingSeparator ?? ""

    func test_plain_int_1234_isGroupedLikeOtherNumbersOfThePhone() {
        XCTAssertEqual(KcalFormat.plain(1234), "1\(group)234")
    }

    func test_plain_int_zero_isZeroString() {
        XCTAssertEqual(KcalFormat.plain(0), "0")
    }

    func test_plain_int_oneMillion_hasTwoGroupingMarks() {
        XCTAssertEqual(KcalFormat.plain(1_000_000), "1\(group)000\(group)000")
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

    func test_plain_double_1233point7_roundsThenGroups() {
        XCTAssertEqual(KcalFormat.plain(1233.7), "1\(group)234")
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

    func test_oneDecimal_100point0_stripsTrailingZero_returns100() {
        XCTAssertEqual(
            MacroFormat.oneDecimal(100.0),
            "100",
            "Spec §task-2: 'trailing .0 stripped' — 100.0 → '100'. " +
                "Catches: returning '100.0' when the integer check is omitted."
        )
    }

    func test_oneDecimal_100point5_returnsOneDecimalString() {
        XCTAssertEqual(
            MacroFormat.oneDecimal(100.5),
            "100.5",
            "Spec §task-2: 100.5 has a meaningful tenth → '100.5'. " +
                "Catches: truncating to '100' (dropping the decimal half-gram)."
        )
    }

    func test_oneDecimal_2point5_returnsOneDecimalString() {
        XCTAssertEqual(
            MacroFormat.oneDecimal(2.5),
            "2.5",
            "Spec §task-2: 2.5 → '2.5'. " +
                "Catches: Int conversion giving '2' (zero-decimal truncation)."
        )
    }

    func test_oneDecimal_100point04_roundsDownToInteger() {
        XCTAssertEqual(
            MacroFormat.oneDecimal(100.04),
            "100",
            "Spec §task-2: 'rounds at the tenth' — 100.04 rounds to 100.0, trailing .0 stripped → '100'. " +
                "Catches: insufficient rounding showing '100.0' or '100.04'."
        )
    }

    func test_oneDecimal_100point05_roundsUpToOneDecimal() {
        XCTAssertEqual(
            MacroFormat.oneDecimal(100.05),
            "100.1",
            "Spec §task-2: 100.05 rounds to 100.1 at the tenth → '100.1'. " +
                "Catches: floor-rounding that would keep '100.0' → stripped to '100'."
        )
    }

    func test_oneDecimal_zero_returnsZeroString() {
        XCTAssertEqual(
            MacroFormat.oneDecimal(0),
            "0",
            "Spec §task-2: 0 → '0' (integer path, trailing .0 stripped). " +
                "Catches: returning '0.0' from a format string without the integer check."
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

    func test_decimal_70point0_precision1_defaultTrim_stripsToWholeNumber() {
        XCTAssertEqual(
            MacroFormat.decimal(70.0, precision: 1),
            "70",
            "Spec: precision-1 rounding of a whole number, default trimTrailingZeros=true, strips the decimal → '70'. " +
                "Catches: trim inverted (would emit '70.0') or precision ignored entirely."
        )
    }

    func test_decimal_70point0_precision1_trimDisabled_keepsOneDecimal() {
        XCTAssertEqual(
            MacroFormat.decimal(70.0, precision: 1, trimTrailingZeros: false),
            "70.0",
            "Spec: same whole-number input, but trimTrailingZeros=false must NOT strip the decimal → '70.0'. " +
                "Catches: the trim flag being ignored (defaulting to always-trim regardless of the parameter)."
        )
    }

    func test_decimal_70point55_precision1_roundsToOneDecimal_returns70point6() {
        XCTAssertEqual(
            MacroFormat.decimal(70.55, precision: 1),
            "70.6",
            "Hand-computed: 70.55 × 10 = 705.5, rounds away from zero to 706, ÷10 = 70.6 (not a whole number, so " +
                "the trim branch is skipped and it formats as '70.6'). Catches: floor-rounding to '70.5', or the " +
                "trim branch firing incorrectly and stripping to '70'."
        )
    }

    func test_decimal_70_precision0_returnsPlainInteger() {
        XCTAssertEqual(
            MacroFormat.decimal(70, precision: 0),
            "70",
            "Spec: 'precision 0 → integer string'. Catches: precision-0 special case missing, falling through to " +
                "a '%.0f'-style formatter that could add stray characters."
        )
    }

    func test_decimal_70point6_precision0_roundsToNearestInteger_returns71() {
        XCTAssertEqual(
            MacroFormat.decimal(70.6, precision: 0),
            "71",
            "Hand-computed: 70.6 rounds away from zero to 71 at precision 0. Catches: dropped rounding — a " +
                "truncating Int(_:) cast instead of Int(_.rounded()) would wrongly yield '70'."
        )
    }

    func test_decimal_99point96_precision1_roundsUpIntoNewWholeNumber_thenTrims_returns100() {
        XCTAssertEqual(
            MacroFormat.decimal(99.96, precision: 1),
            "100",
            "Hand-computed: 99.96 × 10 = 999.6, rounds away from zero to 1000, ÷10 = 100.0 — a whole number, so " +
                "default trimTrailingZeros strips it to '100'. Catches: rounding applied AFTER the trim check " +
                "instead of before, which would miss the carry into a whole number and emit '100.0' or '99.9'."
        )
    }

    func test_decimal_70point126_precision2_formatsTwoDecimals() {
        XCTAssertEqual(
            MacroFormat.decimal(70.126, precision: 2),
            "70.13",
            "Hand-computed: 70.126 × 100 = 7012.6, rounds away from zero to 7013, ÷100 = 70.13 (not a whole " +
                "number, so it formats with 2 decimals). Catches: precision hardcoded to 1 (generalization " +
                "regression) — a hardcoded precision-1 path would emit '70.1'."
        )
    }

    func test_oneDecimal_equalsDecimalPrecision1_for70point55_regressionGuard() {
        XCTAssertEqual(
            MacroFormat.oneDecimal(70.55),
            MacroFormat.decimal(70.55, precision: 1),
            "Regression guard for the oneDecimal → decimal(_, precision: 1) generalization: the two must stay in " +
                "lockstep for a fractional value. Catches: oneDecimal silently diverging from the shared implementation."
        )
    }

    func test_oneDecimal_equalsDecimalPrecision1_for100_regressionGuard() {
        XCTAssertEqual(
            MacroFormat.oneDecimal(100.0),
            MacroFormat.decimal(100.0, precision: 1),
            "Regression guard for the oneDecimal → decimal(_, precision: 1) generalization: the two must stay in " +
                "lockstep for a whole-number value (default trim). Catches: oneDecimal silently diverging from the " +
                "shared implementation's default trimTrailingZeros behaviour."
        )
    }
}
