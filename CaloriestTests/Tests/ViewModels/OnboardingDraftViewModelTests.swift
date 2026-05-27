import CaloriestShared
import XCTest
@testable import Caloriest

@MainActor
final class OnboardingDraftViewModelTests: BaseTestCase {

    func test_init_defaultState_isEmpty_perSchema5_3() {
        let vm = OnboardingDraftViewModel()

        XCTAssertEqual(vm.username, "",
                       "CLAUDE.md §5.3: deferred-commit — no step writes; VM starts with empty username")
        XCTAssertNil(vm.sex,
                     "CLAUDE.md §5.3: sex not yet collected at init; must be nil")
        XCTAssertNil(vm.dateOfBirth,
                     "CLAUDE.md §5.3: dateOfBirth not yet collected at init; must be nil")
        XCTAssertNil(vm.heightCm,
                     "CLAUDE.md §5.3: heightCm not yet collected; must be nil")
        XCTAssertNil(vm.currentKg,
                     "CLAUDE.md §5.3: currentKg not yet collected; must be nil")
        XCTAssertNil(vm.activity,
                     "CLAUDE.md §5.3: activity has no default — field starts nil; " +
                         "'No default — the field starts nil and Continue stays disabled until user picks a row'")
        XCTAssertNil(vm.goal,
                     "CLAUDE.md §5.3: goal not yet collected; must be nil")
        XCTAssertEqual(vm.paceFraction, 0.10,
                       "CLAUDE.md §5.3: default paceFraction is the Gentle stop (0.10)")
        XCTAssertNil(vm.targetKg,
                     "CLAUDE.md §5.3: targetKg collected at Pace step; nil at init")
        XCTAssertFalse(vm.usernameClaimError,
                       "CLAUDE.md §5.4: usernameClaimError starts false; only set on Reveal collision")
    }

    func test_bmrAndTdee_areNil_whenRequiredFieldsMissing_perDeferred5_3() {
        let vm = OnboardingDraftViewModel()
        XCTAssertNil(vm.bmr,
                     "CLAUDE.md §5.3 deferred-commit: bmr is nil when sex/kg/cm/age not yet collected")
        XCTAssertNil(vm.tdee,
                     "CLAUDE.md §5.3 deferred-commit: tdee is nil when bmr is nil")
    }

    func test_derivedDailyKcal_male80kg175cm56yo_sedentary_lose015_returns1650_perWorkedExample() {
        let vm = OnboardingDraftViewModel()
        vm.sex = .male
        vm.dateOfBirth = Date(timeIntervalSince1970: 0)
        vm.heightCm = 175
        vm.currentKg = 80
        vm.activity = .sedentary
        vm.goal = .lose
        vm.paceFraction = 0.15

        let expectedAge = 56
        XCTAssertEqual(vm.ageYears, expectedAge,
                       "Worked-example pre-condition: DOB 1970-01-01 must resolve to age 56 in 2026 (Jan birthday already passed). " +
                           "If this assertion fails the calendar year has rolled forward and the worked example below needs updating.")
        XCTAssertEqual(vm.bmr ?? .nan, 1618.75, accuracy: 0.01,
                       "CLAUDE.md §7.4 / caloriest-bmr-math §1: Mifflin-St Jeor male = 10×80 + 6.25×175 − 5×56 + 5 = " +
                           "800 + 1093.75 − 280 + 5 = 1618.75")
        XCTAssertEqual(vm.tdee ?? .nan, 1942.5, accuracy: 0.01,
                       "CLAUDE.md §7.4 / caloriest-bmr-math §2: TDEE = BMR × sedentary(1.2) = 1618.75 × 1.2 = 1942.5")
        XCTAssertEqual(vm.dailyKcalRaw, 1650,
                       "CLAUDE.md §7.4: dailyKcalRaw = round(1942.5 × 0.85 / 10) × 10 = round(165.1125) × 10 = 165 × 10 = 1650")
    }

    func test_derivedPacePerWeekKg_male80kg175cm56yo_sedentary_lose015_returnsWishnofsky() throws {
        let vm = OnboardingDraftViewModel()
        vm.sex = .male
        vm.dateOfBirth = Date(timeIntervalSince1970: 0)
        vm.heightCm = 175
        vm.currentKg = 80
        vm.activity = .sedentary
        vm.goal = .lose
        vm.paceFraction = 0.15

        XCTAssertEqual(vm.ageYears, 56,
                       "Worked-example pre-condition: DOB 1970-01-01 resolves to age 56 in 2026. " +
                           "If this assertion fails the calendar year has rolled forward and the worked example below needs updating.")
        let pacePerWeekKg = try XCTUnwrap(vm.pacePerWeekKgDerived,
                                          "CLAUDE.md §5.3: pacePerWeekKgDerived must be non-nil for goal != .maintain")
        XCTAssertEqual(pacePerWeekKg, 0.2649, accuracy: 0.0001,
                       "caloriest-bmr-math §3 (Wishnofsky-7700 identity): " +
                           "pacePerWeekKg = paceFraction × tdee × 7 / 7700 = 0.15 × 1942.5 × 7 / 7700 = " +
                           "2039.625 / 7700 = 0.264886… ≈ 0.2649 kg/week. " +
                           "TDEE derivation in test_derivedDailyKcal_…_returns1650_perWorkedExample.")
    }

    func test_pacePerWeekKgDerived_isNil_forMaintainGoal_perSchema5_3() {
        let vm = OnboardingDraftViewModel()
        vm.sex = .male
        vm.dateOfBirth = Date(timeIntervalSince1970: -883_612_800)
        vm.heightCm = 175
        vm.currentKg = 80
        vm.activity = .moderate
        vm.goal = .maintain
        vm.paceFraction = 0.10

        XCTAssertNil(vm.pacePerWeekKgDerived,
                     "CLAUDE.md §5.3: 'maintain leaves pacePerWeekKg nil'; " +
                         "Wishnofsky conversion only applies when goal != .maintain")
    }

    func test_pacePerWeekKgDerived_isNonNil_forLoseGoal_perSchema5_3() {
        let vm = OnboardingDraftViewModel()
        vm.sex = .male
        vm.dateOfBirth = Date(timeIntervalSince1970: -883_612_800)
        vm.heightCm = 175
        vm.currentKg = 80
        vm.activity = .moderate
        vm.goal = .lose
        vm.paceFraction = 0.15

        XCTAssertNotNil(vm.pacePerWeekKgDerived,
                        "CLAUDE.md §5.3: pacePerWeekKgDerived must be non-nil for goal == .lose " +
                            "when all profile fields are set")
    }

    func test_deficitPct_negativeForLose_perSchema5_3() {
        let vm = OnboardingDraftViewModel()
        vm.goal = .lose
        vm.paceFraction = 0.15

        XCTAssertEqual(vm.deficitPct, -0.15, accuracy: 0.0001,
                       "CLAUDE.md §6: 'deficitPct = ±paceFraction (negative for lose)'; " +
                           "paceFraction=0.15 lose → deficitPct = -0.15")
    }

    func test_deficitPct_positiveForGain_perSchema5_3() {
        let vm = OnboardingDraftViewModel()
        vm.goal = .gain
        vm.paceFraction = 0.10

        XCTAssertEqual(vm.deficitPct, 0.10, accuracy: 0.0001,
                       "CLAUDE.md §6: 'deficitPct = ±paceFraction (positive for gain)'; " +
                           "paceFraction=0.10 gain → deficitPct = +0.10")
    }

    func test_deficitPct_maintainGoal_spec_requiresNil_butVMReturns0_perSchema6_bugVM1() {
        let vm = OnboardingDraftViewModel()
        vm.goal = .maintain
        vm.paceFraction = 0.10

        XCTExpectFailure(
            "CLAUDE.md §6: 'deficitPct: number? … maintain leaves nil'. " +
                "Production: Caloriest/ViewModels/OnboardingDraftViewModel.swift " +
                "`var deficitPct: Double` returns 0.0 for .maintain, not Double?/nil. " +
                "Bug #VM-1: deficitPct should be Double? and return nil when goal == .maintain. " +
                "The Firestore schema declares deficitPct as nullable (number?); " +
                "returning 0.0 risks writing deficitPct: 0 to Firestore for a maintain user, " +
                "contradicting the schema. Fix: change return type to Optional<Double> and return nil for .maintain."
        ) {
            XCTAssertNil(vm.deficitPct as Double?,
                         "CLAUDE.md §6: deficitPct must be nil when goal == .maintain; spec source: §6 'maintain leaves nil'")
        }
    }

    func test_floorEngaged_false_whenRequiredFieldsMissing() {
        let vm = OnboardingDraftViewModel()
        XCTAssertFalse(vm.floorEngaged,
                       "CLAUDE.md §7.4: floorEngaged requires sex + tdee + dailyKcalRaw; " +
                           "returns false when any are missing")
    }

    func test_floorEngaged_male55kg160cm84yo_sedentary_lose020_engagesFloor_perWorkedExample() {
        let vm = OnboardingDraftViewModel()
        vm.sex = .male
        vm.dateOfBirth = Date(timeIntervalSince1970: -883_612_800)
        vm.heightCm = 160
        vm.currentKg = 55
        vm.activity = .sedentary
        vm.goal = .lose
        vm.paceFraction = 0.20

        XCTAssertEqual(vm.ageYears, 84,
                       "Worked-example pre-condition: DOB 1942-01-01 (ts=-883_612_800) resolves to age 84 in 2026 " +
                           "(Jan birthday already passed). If this assertion fails the calendar year has rolled forward " +
                           "and the worked example below needs updating; the math headroom (raw 1090 vs floor 1500) " +
                           "absorbs ±1 year of age drift.")
        XCTAssertEqual(vm.bmr ?? .nan, 1135.0, accuracy: 0.01,
                       "CLAUDE.md §7.4 / caloriest-bmr-math §1: Mifflin-St Jeor male = 10×55 + 6.25×160 − 5×84 + 5 = " +
                           "550 + 1000 − 420 + 5 = 1135")
        XCTAssertEqual(vm.tdee ?? .nan, 1362.0, accuracy: 0.01,
                       "CLAUDE.md §7.4 / caloriest-bmr-math §2: TDEE = 1135 × sedentary(1.2) = 1362")
        XCTAssertEqual(vm.dailyKcalRaw, 1090,
                       "CLAUDE.md §7.4: dailyKcalRaw = round(1362 × 0.80 / 10) × 10 = round(108.96) × 10 = 109 × 10 = 1090")
        let floor = KcalFloor.effective(for: .male, tdee: 1362.0)
        XCTAssertEqual(floor, 1500,
                       "CLAUDE.md §7.4 / caloriest-bmr-math §4: effective floor = max(NHLBI_male=1500, 0.6×TDEE=817.2) = 1500")
        XCTAssertTrue(vm.floorEngaged,
                      "CLAUDE.md §7.4: floorEngaged true when dailyKcalRaw (1090) < effective floor (1500). " +
                          "Spec: 'before display, the raw target is clamped to max(NHLBI_minimum, 0.6 × TDEE)' — " +
                          "engaging this clamp must fire the Reveal floor-clamp toast.")
    }

    func test_macroSplit_isDefault_perSchema7_4() {
        let vm = OnboardingDraftViewModel()
        let split = vm.macroSplit
        XCTAssertEqual(split.protein, MacroSplit.default.protein, accuracy: 0.0001,
                       "CLAUDE.md §7.4: 'Macro split default: 30 % P / 30 % F / 40 % C'")
        XCTAssertEqual(split.fat, MacroSplit.default.fat, accuracy: 0.0001,
                       "CLAUDE.md §7.4: fat fraction must equal default 0.30")
        XCTAssertEqual(split.carbs, MacroSplit.default.carbs, accuracy: 0.0001,
                       "CLAUDE.md §7.4: carbs fraction must equal default 0.40")
    }
}
