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
        vm.dateOfBirth = TestDates.dob1970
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
        vm.dateOfBirth = TestDates.dob1970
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
        vm.dateOfBirth = TestDates.dob1942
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
        vm.dateOfBirth = TestDates.dob1942
        vm.heightCm = 175
        vm.currentKg = 80
        vm.activity = .moderate
        vm.goal = .lose
        vm.paceFraction = 0.15

        XCTAssertNotNil(vm.pacePerWeekKgDerived,
                        "CLAUDE.md §5.3: pacePerWeekKgDerived must be non-nil for goal == .lose " +
                            "when all profile fields are set")
    }

    func test_deficitPct_negativeForLose_perSchema6() throws {
        let vm = OnboardingDraftViewModel()
        vm.goal = .lose
        vm.paceFraction = 0.15

        let deficitPct = try XCTUnwrap(vm.deficitPct,
                                       "CLAUDE.md §6: deficitPct must be non-nil for goal == .lose")
        XCTAssertEqual(deficitPct, -0.15, accuracy: 0.0001,
                       "CLAUDE.md §6: 'deficitPct = ±paceFraction (negative for lose)'; " +
                           "paceFraction=0.15 lose → deficitPct = -0.15")
    }

    func test_deficitPct_positiveForGain_perSchema6() throws {
        let vm = OnboardingDraftViewModel()
        vm.goal = .gain
        vm.paceFraction = 0.10

        let deficitPct = try XCTUnwrap(vm.deficitPct,
                                       "CLAUDE.md §6: deficitPct must be non-nil for goal == .gain")
        XCTAssertEqual(deficitPct, 0.10, accuracy: 0.0001,
                       "CLAUDE.md §6: 'deficitPct = ±paceFraction (positive for gain)'; " +
                           "paceFraction=0.10 gain → deficitPct = +0.10")
    }

    func test_deficitPct_maintainGoal_isNil_perSchema6() {
        let vm = OnboardingDraftViewModel()
        vm.goal = .maintain
        vm.paceFraction = 0.10

        XCTAssertNil(vm.deficitPct,
                     "CLAUDE.md §6: 'deficitPct: number? … maintain leaves nil'. " +
                         "Returning nil (not 0.0) is required so the Reveal commit's PrivateProfile.init(from:) " +
                         "writes a nil/absent deficitPct field to /users/{uid}/private/profile rather than " +
                         "deficitPct: 0, which would contradict the nullable schema for maintain users.")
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
        vm.dateOfBirth = TestDates.dob1942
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

    func test_reclampPace_maintainGoal_isNoOp_perSchema7_4() {
        let vm = OnboardingDraftViewModel()
        vm.sex = .male
        vm.dateOfBirth = TestDates.dob1970
        vm.heightCm = 175
        vm.currentKg = 80
        vm.activity = .sedentary
        vm.paceFraction = 0.17

        vm.goal = .maintain

        XCTAssertEqual(vm.paceFraction, 0.17, accuracy: 0.0001,
                       "CLAUDE.md §7.4: reclampPace() early-returns when goal == .maintain; " +
                           "paceFraction=0.17 must remain unchanged. " +
                           "Catches: removing the maintain guard would snap 0.17 to a valid lose/gain stop.")
    }

    func test_reclampPace_missingSex_isNoOp_perSchema7_4() {
        let vm = OnboardingDraftViewModel()
        vm.dateOfBirth = TestDates.dob1970
        vm.heightCm = 175
        vm.currentKg = 80
        vm.goal = .lose
        vm.paceFraction = 0.17

        vm.activity = .moderate

        XCTAssertEqual(vm.paceFraction, 0.17, accuracy: 0.0001,
                       "CLAUDE.md §7.4: reclampPace() guard requires sex; missing sex → no-op. " +
                           "Catches: relaxing the guard would use a default sex and snap 0.17 → 0.10.")
    }

    func test_reclampPace_missingTdeeInputs_isNoOp_perSchema7_4() {
        let vm = OnboardingDraftViewModel()
        vm.heightCm = 175
        vm.currentKg = 80
        vm.activity = .sedentary
        vm.goal = .lose
        vm.paceFraction = 0.17

        vm.sex = .male

        XCTAssertNil(vm.ageYears,
                     "Pre-condition: dateOfBirth not set → ageYears nil → BMR nil → TDEE nil")
        XCTAssertNil(vm.tdee,
                     "Pre-condition: TDEE must be nil when dateOfBirth (and hence ageYears) is missing")
        XCTAssertEqual(vm.paceFraction, 0.17, accuracy: 0.0001,
                       "CLAUDE.md §7.4: reclampPace() guard requires tdee; tdee nil → no-op. " +
                           "Catches: omitting the `let tdee` guard would attempt a clamp with an undefined TDEE.")
    }

    func test_reclampPace_loseGoal_outOfSetFraction_snapsToNextLowerValidStop_perSchema5_3() {
        let vm = OnboardingDraftViewModel()
        vm.sex = .male
        vm.dateOfBirth = TestDates.dob1970
        vm.heightCm = 175
        vm.currentKg = 80
        vm.goal = .lose
        vm.paceFraction = 0.13

        vm.activity = .sedentary

        XCTAssertEqual(vm.ageYears, 56,
                       "Worked-example pre-condition: DOB 1970 → age 56 in 2026; " +
                           "BMR = 10×80 + 6.25×175 − 5×56 + 5 = 1618.75; TDEE = 1618.75×1.2 = 1942.5. " +
                           "All three lose stops valid: 0.20 → 1554 ≥ floor 1500.")
        XCTAssertEqual(vm.paceFraction, 0.10, accuracy: 0.0001,
                       "CLAUDE.md §7.4 / caloriest-bmr-math §3 / CLAUDE.md §5.3 reclampIfNeeded: " +
                           "paceFraction=0.13 is not in the stop set {0.10,0.15,0.20}; " +
                           "clamp returns highest stop ≤ 0.13 = 0.10. " +
                           "Catches: returning nearest stop (0.15) or leaving 0.13 unchanged.")
    }

    func test_reclampPace_loseGoal_filteredStop020_clampsToHighestValidStop_perSchema7_4() {
        let vm = OnboardingDraftViewModel()
        vm.sex = .male
        vm.dateOfBirth = TestDates.dob1970
        vm.heightCm = 165
        vm.currentKg = 75
        vm.goal = .lose
        vm.paceFraction = 0.20

        vm.activity = .sedentary

        XCTAssertEqual(vm.ageYears, 56,
                       "Pre-condition: DOB 1970 → age 56; " +
                           "BMR = 10×75 + 6.25×165 − 5×56 + 5 = 750+1031.25−280+5 = 1506.25; " +
                           "TDEE = 1506.25×1.2 = 1807.5")
        XCTAssertEqual(vm.tdee ?? .nan, 1807.5, accuracy: 0.1,
                       "Pre-condition: TDEE must equal 1807.5 for the floor-filter scenario")
        let floor = KcalFloor.effective(for: .male, tdee: 1807.5)
        XCTAssertEqual(floor, 1500,
                       "Floor = max(NHLBI_male=1500, 0.6×1807.5=1084.5) = 1500")
        XCTAssertEqual(vm.paceFraction, 0.15, accuracy: 0.0001,
                       "CLAUDE.md §7.4: 0.20 stop target = 1807.5×0.80 = 1446 < floor 1500 → filtered out. " +
                           "Valid stops = {0.10,0.15}; clamp(0.20) = highest stop ≤ 0.20 = 0.15. " +
                           "Catches: allowing the 0.20 stop through without floor-filter (paceFraction stays 0.20); " +
                           "or snapping to 0.10 instead of the highest valid stop 0.15.")
    }

    func test_reclampPace_gainGoal_allStopsAlwaysSelectable_noFloorFilter_perSchema7_4() {
        let vm = OnboardingDraftViewModel()
        vm.sex = .female
        vm.dateOfBirth = TestDates.dob1942
        vm.heightCm = 155
        vm.currentKg = 50
        vm.activity = .sedentary
        vm.paceFraction = 0.15

        vm.goal = .gain

        XCTAssertEqual(vm.ageYears, 84,
                       "Pre-condition: DOB 1942 → age 84 in 2026; " +
                           "BMR female = 10×50 + 6.25×155 − 5×84 − 161 = 500+968.75−420−161 = 887.75; " +
                           "TDEE = 887.75×1.2 = 1065.3. " +
                           "If lose-filter were applied: 0.15 stop → 1065.3×0.85=905.5 < female floor 1200 → filtered. " +
                           "Gain has NO floor filter per CLAUDE.md §7.4.")
        XCTAssertEqual(vm.paceFraction, 0.15, accuracy: 0.0001,
                       "CLAUDE.md §7.4: gain stops {0.05,0.10,0.15} are never floor-filtered; " +
                           "0.15 is an exact match in rawGain → clamp returns 0.15 unchanged. " +
                           "Catches: applying a floor filter to gain would remove 0.15 at this low TDEE " +
                           "and snap paceFraction to 0.10.")
    }

    func test_reclampPace_gainGoal_lowFractionStillInGainStops_perSchema7_4() {
        let vm = OnboardingDraftViewModel()
        vm.sex = .female
        vm.dateOfBirth = TestDates.dob1942
        vm.heightCm = 155
        vm.currentKg = 50
        vm.activity = .sedentary
        vm.paceFraction = 0.05

        vm.goal = .gain

        XCTAssertEqual(vm.paceFraction, 0.05, accuracy: 0.0001,
                       "CLAUDE.md §7.4: 0.05 (Lean Bulk) is the lowest gain stop; " +
                           "clamp returns exact match. Catches: off-by-one in stop set membership.")
    }

    func test_reclampPace_alreadyValidStop_idempotent_perSchema5_3() {
        let vm = OnboardingDraftViewModel()
        vm.sex = .male
        vm.dateOfBirth = TestDates.dob1970
        vm.heightCm = 175
        vm.currentKg = 80
        vm.activity = .sedentary
        vm.goal = .lose
        vm.paceFraction = 0.15

        vm.sex = .male

        XCTAssertEqual(vm.paceFraction, 0.15, accuracy: 0.0001,
                       "CLAUDE.md §5.3 reclampIfNeeded (idempotence): paceFraction=0.15 is already " +
                           "in the valid stop set for this profile; reclamp is a no-op. " +
                           "Note: paceFraction has no didSet, so a clamp write cannot re-trigger reclampPace() — " +
                           "convergence is guaranteed by design. " +
                           "Catches: a reclamp that returns a different stop for an already-valid input.")
    }
}
