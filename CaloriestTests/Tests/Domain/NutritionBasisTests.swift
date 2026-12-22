import XCTest
@testable import Caloriest

@MainActor
final class NutritionBasisTests: BaseTestCase {

    func test_switchablePortion_nil_returnsNil() {
        XCTAssertNil(
            NutritionBasis.switchablePortion(nil),
            "Spec: switchablePortion(nil) must be nil — no stored portion means no basis switch to offer. " +
                "Catches: a mutant that force-unwraps or defaults the missing value to something switchable."
        )
    }

    func test_switchablePortion_zero_returnsNil() {
        XCTAssertNil(
            NutritionBasis.switchablePortion(0),
            "Spec: 0 must be nil — the `grams > 0` guard rejects zero. Catches: a `>=` used instead of `>`, " +
                "which would let 0 through as a bogus switchable portion."
        )
    }

    func test_switchablePortion_negative_returnsNil() {
        XCTAssertNil(
            NutritionBasis.switchablePortion(-5),
            "Spec: -5 must be nil. Catches: a missing or sign-flipped positivity check that would let a " +
                "negative portion through as switchable."
        )
    }

    func test_switchablePortion_exactly100_returnsNil() {
        XCTAssertNil(
            NutritionBasis.switchablePortion(100),
            "Spec: 100 must be nil — display-equal to the per-100 basis, so switching would show identical " +
                "numbers under a different label. Catches: a missing or inverted PortionClamp.sameGrams(_, 100) guard."
        )
    }

    func test_switchablePortion_100point04_formatsTo100_returnsNil() {
        XCTAssertNil(
            NutritionBasis.switchablePortion(100.04),
            "Spec boundary: 100.04 formats to \"100\" via MacroFormat.oneDecimal (100.04×10=1000.4 rounds to " +
                "1000 → \"100\"), display-equal to 100 → nil. Catches: an exact-Double compare (100.04 != 100) " +
                "that would wrongly treat this as switchable, exposing a redundant near-identical portion basis."
        )
    }

    func test_switchablePortion_99point96_formatsTo100_returnsNil() {
        XCTAssertNil(
            NutritionBasis.switchablePortion(99.96),
            "Spec boundary from below: 99.96×10=999.6 rounds to 1000 → \"100\", display-equal to 100 → nil. " +
                "Catches: a one-sided display-equality check that only catches values above 100, not below."
        )
    }

    func test_switchablePortion_100point05_formatsTo100point1_returnsValue() {
        XCTAssertEqual(
            NutritionBasis.switchablePortion(100.05),
            100.05,
            "Spec boundary just outside display-equality: 100.05×10=1000.5 rounds (half away from zero) to " +
                "1001 → \"100.1\" ≠ \"100\" → switchable. Catches: an overly-loose equality (e.g. integer-rounding " +
                "the comparison) that would incorrectly swallow every value merely close to 100."
        )
    }

    func test_switchablePortion_99point9_returnsValue() {
        XCTAssertEqual(
            NutritionBasis.switchablePortion(99.9),
            99.9,
            "Spec: 99.9 formats to \"99.9\", not display-equal to \"100\" → switchable. Catches: a coarse " +
                "tolerance (rounding to the nearest whole gram) that would collapse 99.9 into 100."
        )
    }

    func test_switchablePortion_120_returnsValue() {
        XCTAssertEqual(
            NutritionBasis.switchablePortion(120),
            120,
            "Spec: a clearly-distinct portion (120) must pass through unchanged. Catches: the function always " +
                "returning nil regardless of input."
        )
    }

    func test_switchablePortion_0point1_returnsValue() {
        XCTAssertEqual(
            NutritionBasis.switchablePortion(0.1),
            0.1,
            "Spec: a tiny but positive portion (0.1) is still > 0 and not display-equal to 100 → switchable. " +
                "Catches: a positivity check that silently truncates to Int before comparing, which would read " +
                "0.1 as 0 and reject it."
        )
    }

    func test_perPortionMacros_per100Nil_returnsNil() {
        XCTAssertNil(
            NutritionBasis.perPortionMacros(per100: nil, portionGrams: 120),
            "Spec: a nil per100 must produce nil — never fabricate macros from an absent baseline. Catches: a " +
                "mutant that substitutes CachedMacros.zero for a missing per100 instead of refusing to compute."
        )
    }

    func test_perPortionMacros_portionNil_returnsNil() {
        XCTAssertNil(
            NutritionBasis.perPortionMacros(per100: CachedMacros(kcal: 539, p: 6.3, f: 30.8, c: 57.6), portionGrams: nil),
            "Spec: a nil portion must produce nil. Catches: a mutant that defaults the missing portion to 100 " +
                "(silently rendering the per-100 basis a second time under the 'per portion' label)."
        )
    }

    func test_perPortionMacros_portionZero_returnsNil() {
        XCTAssertNil(
            NutritionBasis.perPortionMacros(per100: CachedMacros(kcal: 539, p: 6.3, f: 30.8, c: 57.6), portionGrams: 0),
            "Spec: portionGrams == 0 must produce nil, not CachedMacros.zero. Catches: a `>= 0` guard that lets " +
                "zero through and returns an honest-looking-but-fabricated all-zero macro set."
        )
    }

    func test_perPortionMacros_portionNegative_returnsNil() {
        XCTAssertNil(
            NutritionBasis.perPortionMacros(per100: CachedMacros(kcal: 539, p: 6.3, f: 30.8, c: 57.6), portionGrams: -10),
            "Spec: a negative portion must produce nil. Catches: a missing sign guard that would scale per100 by " +
                "a negative factor and surface negative macros."
        )
    }

    func test_perPortionMacros_workedExample539_6_3_30_8_57_6_at120g_scalesAllFourFields() throws {
        let per100 = CachedMacros(kcal: 539, p: 6.3, f: 30.8, c: 57.6)
        let scaled = try XCTUnwrap(
            NutritionBasis.perPortionMacros(per100: per100, portionGrams: 120),
            "perPortionMacros must be non-nil for a valid per100 and a positive portion."
        )
        XCTAssertEqual(scaled.kcal, 646.8, accuracy: 1e-9,
                       "Hand-computed: 539 × 120/100 = 646.8 kcal. Catches: dividing by the wrong denominator " +
                           "(e.g. ×100/120, the inverse scale) or leaving kcal unscaled.")
        XCTAssertEqual(scaled.p, 7.56, accuracy: 1e-9,
                       "Hand-computed: 6.3 × 1.2 = 7.56 g protein. Catches: p swapped with another field or " +
                           "scaled by a stale factor.")
        XCTAssertEqual(scaled.f, 36.96, accuracy: 1e-9,
                       "Hand-computed: 30.8 × 1.2 = 36.96 g fat. Catches: f left unscaled (would read 30.8) or " +
                           "swapped with p/c.")
        XCTAssertEqual(scaled.c, 69.12, accuracy: 1e-9,
                       "Hand-computed: 57.6 × 1.2 = 69.12 g carbs. Catches: c left unscaled (would read 57.6) or " +
                           "swapped with kcal.")
    }

    func test_perPortionMacros_kcal250_at40g_returns100() throws {
        let per100 = CachedMacros(kcal: 250, p: 1, f: 1, c: 1)
        let scaled = try XCTUnwrap(NutritionBasis.perPortionMacros(per100: per100, portionGrams: 40))
        XCTAssertEqual(scaled.kcal, 100, accuracy: 1e-9,
                       "Hand-computed: 250 × 40/100 = 100 kcal. Catches: an off-by-factor-of-10 bug in the " +
                           "portion/100 division.")
    }

    func test_perPortionKcal_539_at120g_returns646_8() throws {
        let value = try XCTUnwrap(NutritionBasis.perPortionKcal(per100Kcal: 539, portionGrams: 120))
        XCTAssertEqual(value, 646.8, accuracy: 1e-9,
                       "Hand-computed: 539 × 120/100 = 646.8. Same worked example as perPortionMacros — the two " +
                           "kcal paths must agree exactly. Catches: perPortionKcal using a different (e.g. rounded) " +
                           "formula than perPortionMacros's kcal field.")
    }

    func test_perPortionKcal_250_at40g_returns100() throws {
        let value = try XCTUnwrap(NutritionBasis.perPortionKcal(per100Kcal: 250, portionGrams: 40))
        XCTAssertEqual(value, 100, accuracy: 1e-9,
                       "Hand-computed: 250 × 40/100 = 100.")
    }

    func test_perPortionKcal_nilKcal_returnsNil() {
        XCTAssertNil(
            NutritionBasis.perPortionKcal(per100Kcal: nil, portionGrams: 120),
            "Spec: a nil per100Kcal must produce nil — honest-numbers, never fabricate a kcal figure. Catches: " +
                "a `?? 0` default that would surface a fake 0 kcal instead of refusing to compute."
        )
    }

    func test_perPortionKcal_portionZero_returnsNil() {
        XCTAssertNil(
            NutritionBasis.perPortionKcal(per100Kcal: 539, portionGrams: 0),
            "Spec: portionGrams == 0 must produce nil, not 0 kcal (which would read as an honest zero-calorie " +
                "portion). Catches: a `>= 0` guard letting zero multiply through."
        )
    }

    func test_perPortionKcal_portionNegative_returnsNil() {
        XCTAssertNil(
            NutritionBasis.perPortionKcal(per100Kcal: 539, portionGrams: -1),
            "Spec: a negative portion must produce nil. Catches: a missing sign guard producing a negative kcal."
        )
    }

    func test_perPortionKcal_portionNil_returnsNil() {
        XCTAssertNil(
            NutritionBasis.perPortionKcal(per100Kcal: 539, portionGrams: nil),
            "Spec: a nil portion must produce nil. Catches: a force-unwrap or a silent default to 100 that would " +
                "quietly re-derive the per-100 value under the per-portion label."
        )
    }

    func test_amountLabel_120grams_notLiquid_returns120g() {
        XCTAssertEqual(
            NutritionBasis.amountLabel(grams: 120, isLiquid: false),
            "120 g",
            "Spec: amountLabel composes MacroFormat.oneDecimal(120)=\"120\" with unitShort(isLiquid:false)=\"g\". " +
                "Catches: the unit swapped to \"ml\" for a non-liquid food."
        )
    }

    func test_amountLabel_120grams_liquid_returns120ml() {
        XCTAssertEqual(
            NutritionBasis.amountLabel(grams: 120, isLiquid: true),
            "120 ml",
            "Spec: liquid unit is \"ml\". Catches: the isLiquid flag being ignored (always \"g\")."
        )
    }

    func test_amountLabel_99point9_notLiquid_returns99point9g() {
        XCTAssertEqual(
            NutritionBasis.amountLabel(grams: 99.9, isLiquid: false),
            "\(DecimalText.shown("99.9")) g",
            "Spec: one decimal place is preserved when the value isn't a whole number. Catches: a mutant that " +
                "rounds to the nearest whole gram before labelling, which would read \"100 g\" here."
        )
    }

    func test_amountLabel_100point04_liquid_formatsGramsTo100_returns100ml() {
        XCTAssertEqual(
            NutritionBasis.amountLabel(grams: 100.04, isLiquid: true),
            "100 ml",
            "Spec: MacroFormat.oneDecimal(100.04) trims to \"100\" (rounds to 100.0, trailing zero stripped). " +
                "Catches: a label formatter that prints the raw untrimmed value (\"100.0 ml\") instead of the " +
                "shared display format."
        )
    }

    func test_rawValue_per100_decodesToCase() throws {
        let basis = try XCTUnwrap(
            NutritionBasis(rawValue: "per100"),
            "Spec: the wire/storage raw value \"per100\" must decode to .per100 — this is the persisted " +
                "@AppStorage(previewNutritionBasis) contract."
        )
        XCTAssertEqual(basis, .per100,
                       "Catches: the raw value string drifting from the case name (e.g. \"per-100\") which would " +
                           "silently reset every stored preference to the failable-init nil path.")
    }

    func test_rawValue_perPortion_decodesToCase() throws {
        let basis = try XCTUnwrap(NutritionBasis(rawValue: "perPortion"))
        XCTAssertEqual(basis, .perPortion,
                       "Catches: the raw value string drifting from the case name.")
    }

    func test_rawValue_unknown_returnsNil() {
        XCTAssertNil(
            NutritionBasis(rawValue: "bogus"),
            "Spec: an unrecognised raw value must fail the initializer (returns nil), never silently coerce to " +
                "a default case. Catches: a custom init that maps unknown strings to .per100 instead of failing."
        )
    }

    func test_storageKey_equalsPreviewNutritionBasis() {
        XCTAssertEqual(
            NutritionBasis.storageKey,
            "previewNutritionBasis",
            "Spec: storageKey is the persisted @AppStorage key consumed by FoodPreviewCard and " +
                "NutritionBasisMenuPicker. Catches: a key rename in one of the two call sites that would " +
                "desynchronize the stored preference between the card and the picker."
        )
    }
}
