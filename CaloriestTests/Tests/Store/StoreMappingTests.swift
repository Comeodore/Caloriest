import CaloriestStore
import XCTest
@testable import Caloriest

@MainActor
final class StoreMappingTests: BaseTestCase {

    private let lowerCaseId = "ab12cd34-ef56-4a78-9b01-23456789abcd"
    private let upperCaseId = "AB12CD34-EF56-4A78-9B01-23456789ABCD"

    func test_rowId_isTheUpperCaseTextOfTheUUID() throws {
        let id = try XCTUnwrap(UUID(uuidString: lowerCaseId))

        XCTAssertEqual(RowID.text(id), upperCaseId,
                       "Plan, Taken: 'Ids are String in the app's models: the upper-case text of the row's UUID.'")
    }

    func test_rowId_readsTheBareIdInEitherCase() throws {
        let id = try XCTUnwrap(UUID(uuidString: lowerCaseId))

        XCTAssertEqual(RowID.uuid(upperCaseId), id, "The id the app itself writes must be read back as the same row.")
        XCTAssertEqual(RowID.uuid(lowerCaseId), id, "A UUID is the same row whatever the case of its text.")
    }

    func test_rowId_readsAReferenceWrittenAsFoodsSlashId() throws {
        let id = try XCTUnwrap(UUID(uuidString: lowerCaseId))

        XCTAssertEqual(RowID.uuid("foods/\(upperCaseId)"), id,
                       "Plan, Taken: 'a reference that still arrives as foods/<id> is read too (RowID.uuid)'.")
        XCTAssertEqual(RowID.uuid("ingredients/\(upperCaseId)"), id,
                       "Recipe ingredients were referenced as ingredients/<id>; the id after the slash is the row.")
    }

    func test_rowId_garbageReadsAsNil() {
        XCTAssertNil(RowID.uuid(nil), "No reference is no row.")
        XCTAssertNil(RowID.uuid(""), "An empty reference is no row.")
        XCTAssertNil(RowID.uuid("mock-food-1"), "An id of the old store (not a UUID) must not turn into some row.")
        XCTAssertNil(RowID.uuid("foods/"), "A path without an id is no row.")
        XCTAssertNil(RowID.uuid("foods/not-a-uuid"), "A path that ends in garbage is no row.")
        XCTAssertNil(RowID.uuid("AB12CD34-EF56-4A78-9B01"), "A cut UUID is no row.")
    }

    func test_unknownMacros_inTheApp_areNilInTheStore() {
        let unknown = CachedMacros(kcal: 250, p: 0, f: 0, c: 0)

        XCTAssertNil(unknown.nutrition.macros,
                     "Plan, Taken 'Unknown macros': all three 0 with kcal above 0 is 'unknown', stored as no macros.")
        XCTAssertEqual(unknown.nutrition.kcal, 250, "The calories of a product without macros are kept.")
    }

    func test_unknownMacros_inTheStore_areThreeZerosWithKcalInTheApp() {
        let shown = CachedMacros(Nutrition(kcal: 250, macros: nil))

        XCTAssertEqual(shown, CachedMacros(kcal: 250, p: 0, f: 0, c: 0),
                       "Plan, Taken 'Unknown macros': in the screens' models unknown stays three zeros with kcal above 0.")
        XCTAssertTrue(shown.areMacrosUnknown, "This is the shape the app shows '—' for (AC-11).")
    }

    func test_knownMacros_surviveBothDirections() {
        let known = CachedMacros(kcal: 250, p: 10, f: 5, c: 40)

        XCTAssertEqual(known.nutrition, Nutrition(kcal: 250, macros: Macros(protein: 10, fat: 5, carbs: 40)),
                       "Known macros are written as they are.")
        XCTAssertEqual(CachedMacros(known.nutrition), known, "Known macros are read back as they were written.")
    }

    func test_oneKnownMacro_keepsAllThreeKnown() {
        let butter = CachedMacros(kcal: 717, p: 0, f: 81, c: 0)

        XCTAssertEqual(butter.nutrition.macros, Macros(protein: 0, fat: 81, carbs: 0),
                       "Only all three zeros mean 'unknown'. A product with fat and no protein has honest zeros.")
    }

    func test_honestZeroProduct_staysKnownZeros() {
        let water = CachedMacros(kcal: 0, p: 0, f: 0, c: 0)

        XCTAssertEqual(water.nutrition.macros, Macros(protein: 0, fat: 0, carbs: 0),
                       "0 kcal with 0/0/0 is a real product (water): its macros are known zeros, not 'unknown'.")
        XCTAssertEqual(CachedMacros(Nutrition(kcal: 0, macros: .zero)), water, "Known zeros are read back as zeros.")
        XCTAssertFalse(CachedMacros(Nutrition(kcal: 0, macros: .zero)).areMacrosUnknown,
                       "Water must show 0 g, not '—'.")
    }

    func test_meals_haveTheSameFourNamesOnBothSides() {
        let names = Meal.allCases.map(\.row.rawValue)

        XCTAssertEqual(names, ["breakfast", "lunch", "dinner", "snacks"],
                       "Design 9: 'Meal.other becomes .snacks'. The store's meals are breakfast, lunch, dinner, snacks.")
        XCTAssertEqual(Meal.snacks.rawValue, "snacks", "The fourth meal is 'snacks' in the app's model too.")
    }

    func test_meals_readBackAsThemselves() {
        for meal in Meal.allCases {
            XCTAssertEqual(Meal(meal.row), meal, "\(meal) must come back from the store as itself.")
        }
        XCTAssertEqual(Meal(CaloriestStore.Meal.snacks), .snacks, "The store's fourth meal is the app's Snacks.")
    }

    func test_sources_areWrittenWithTheStoresNames() {
        XCTAssertEqual(FoodSource.userCreated.row.rawValue, "user_created", "The user's own product is 'user_created'.")
        XCTAssertEqual(FoodSource.zakaz.row.rawValue, "zakaz")
        XCTAssertEqual(FoodSource.silpo.row.rawValue, "silpo")
        XCTAssertEqual(FoodSource.off.row.rawValue, "off")
        XCTAssertEqual(FoodSource.gemini.row.rawValue, "gemini")
    }

    func test_sources_theAppKnows_readBackAsThemselves() {
        for source in FoodSource.allCases {
            XCTAssertEqual(FoodSource(source.row), source, "\(source) must come back from the store as itself.")
        }
    }

    func test_source_theAppDoesNotKnow_isShownAsZakaz() {
        XCTAssertEqual(FoodSource(CaloriestStore.FoodSource(rawValue: "varus")), .zakaz,
                       "CLAUDE.md: a source the app does not know is shown as a shop product (zakaz). " +
                           "The store knows 'varus', the app's screens do not.")
        XCTAssertEqual(FoodSource(CaloriestStore.FoodSource(rawValue: "a_shop_of_next_year")), .zakaz,
                       "Design 9: 'closed sets that may grow are read tolerantly'.")
    }

    func test_source_missing_isTheUsersOwnProduct() {
        XCTAssertEqual(FoodSource(nil), .userCreated, "A product without a source is the user's own product.")
    }

    func test_calendarDay_isTheSameDayOnBothSides() {
        let day = CalendarDay(year: 1990, month: 5, day: 17)

        XCTAssertEqual(day.row.iso, "1990-05-17", "A day is stored as the same calendar day, never as an instant.")
        XCTAssertEqual(CalendarDay(day.row), day, "A day is read back as the same calendar day.")
    }

    func test_bodyAnswers_readBackAsThemselves() {
        for sex in Sex.allCases {
            XCTAssertEqual(Sex(sex.row), sex, "\(sex) must come back from the store as itself.")
        }
        for activity in ActivityLevel.allCases {
            XCTAssertEqual(ActivityLevel(activity.row), activity, "\(activity) must come back from the store as itself.")
        }
        for goal in Goal.allCases {
            XCTAssertEqual(Goal(goal.row), goal, "\(goal) must come back from the store as itself.")
        }
    }

    func test_dayTarget_keepsItsFourNumbers() {
        let target = DayTarget(kcal: 1800, macros: MacroGrams(protein: 135, fat: 60, carbs: 180))

        XCTAssertEqual(target.row, CaloriestStore.DayTarget(kcal: 1800, macros: Macros(protein: 135, fat: 60, carbs: 180)),
                       "A target is written with its calories and its three macros.")
        XCTAssertEqual(DayTarget(target.row), target, "A target is read back as it was written.")
    }

    func test_refusedChange_namesTheSameKindOfChange() {
        XCTAssertEqual(WriteSubject(ChangeSubject.diary), .diary, "AC-14: the banner says which kind of change it was.")
        XCTAssertEqual(WriteSubject(ChangeSubject.product), .product)
        XCTAssertEqual(WriteSubject(ChangeSubject.recipe), .recipe)
        XCTAssertEqual(WriteSubject(ChangeSubject.weight), .weight)
        XCTAssertEqual(WriteSubject(ChangeSubject.dailyTarget), .dailyTarget)
        XCTAssertEqual(WriteSubject(ChangeSubject.plan), .plan)
        XCTAssertEqual(WriteSubject(ChangeSubject.profile), .profile)
    }
}

@MainActor
final class ProfileMappingTests: BaseTestCase {

    private func row(
        goal: CaloriestStore.Goal,
        targetWeightKg: Double?,
        pacePercent: Int?
    ) -> Profile {
        Profile(
            displayName: "Anna",
            sex: .female,
            dateOfBirth: CaloriestStore.CalendarDay(year: 1990, month: 5, day: 17),
            heightCm: 168,
            activity: .light,
            goal: goal,
            targetWeightKg: targetWeightKg,
            pacePercent: pacePercent
        )
    }

    private func profile(goal: Goal, targetKg: Double?, deficitPct: Double?) -> PrivateProfile {
        PrivateProfile(
            displayName: "Anna",
            sex: .female,
            dateOfBirth: CalendarDay(year: 1990, month: 5, day: 17),
            heightCm: 168,
            activity: .light,
            goal: goal,
            targetKg: targetKg,
            deficitPct: deficitPct,
            macroSplit: .default,
            manualDailyKcal: nil,
            manualMacrosG: nil,
            targetHistory: nil
        )
    }

    func test_losing_isAWholePercentInTheStore() {
        let stored = profile(goal: .lose, targetKg: 60, deficitPct: -0.15).row

        XCTAssertEqual(stored.pacePercent, 15, "Lose 15 % of TDEE is deficitPct -0.15 in the app and pace 15 in the store.")
        XCTAssertEqual(stored.goal, .lose)
        XCTAssertEqual(stored.targetWeightKg, 60, "The target weight goes with the goal.")
    }

    func test_losing_writtenWithAPositiveSign_isTheSamePace() {
        XCTAssertEqual(profile(goal: .lose, targetKg: 60, deficitPct: 0.15).row.pacePercent, 15,
                       "DailyTargetTests: -0.15 and +0.15 are the same pace; the store keeps the size, the goal the direction.")
    }

    func test_gaining_isAWholePercentInTheStore() {
        XCTAssertEqual(profile(goal: .gain, targetKg: 70, deficitPct: 0.10).row.pacePercent, 10,
                       "Gain 10 % of TDEE is deficitPct +0.10 in the app and pace 10 in the store.")
    }

    func test_everyPaceTheAppOffers_isItsWholePercent() {
        for (fraction, percent) in [(0.05, 5), (0.10, 10), (0.15, 15), (0.20, 20)] {
            XCTAssertEqual(profile(goal: .lose, targetKg: 60, deficitPct: -fraction).row.pacePercent, percent,
                           "CLAUDE.md Kcal math: lose stops are 10/15/20 %, gain 5/10/15 %. " +
                               "\(fraction) must be stored as the whole percent \(percent), not one below it.")
        }
    }

    func test_storedLosing_isANegativeDeficitInTheApp() throws {
        let shown = PrivateProfile(row(goal: .lose, targetWeightKg: 60, pacePercent: 15), targets: [])

        try assertFractionEqual(XCTUnwrap(shown.deficitPct), -0.15)
        XCTAssertEqual(shown.goal, .lose)
        XCTAssertEqual(shown.targetKg, 60)
    }

    func test_storedGaining_isAPositiveDeficitInTheApp() throws {
        let shown = PrivateProfile(row(goal: .gain, targetWeightKg: 70, pacePercent: 10), targets: [])

        try assertFractionEqual(XCTUnwrap(shown.deficitPct), 0.10)
        XCTAssertEqual(shown.goal, .gain)
    }

    func test_maintain_hasNeitherPaceNorTargetWeightInTheStore() {
        let stored = profile(goal: .maintain, targetKg: 60, deficitPct: -0.15).row

        XCTAssertNil(stored.pacePercent, "Maintain has no pace, also when an older answer is still in the model.")
        XCTAssertNil(stored.targetWeightKg, "Maintain has no target weight (onboarding skips that step).")
    }

    func test_storedMaintain_hasNeitherPaceNorTargetWeightInTheApp() {
        let shown = PrivateProfile(row(goal: .maintain, targetWeightKg: nil, pacePercent: nil), targets: [])

        XCTAssertNil(shown.deficitPct, "Maintain is shown without a pace.")
        XCTAssertNil(shown.targetKg, "Maintain is shown without a target weight.")
        XCTAssertEqual(shown.goal, .maintain)
    }

    func test_bodyAnswers_areReadAsTheyWereWritten() {
        let shown = PrivateProfile(row(goal: .lose, targetWeightKg: 60, pacePercent: 15), targets: [])

        XCTAssertEqual(shown.displayName, "Anna")
        XCTAssertEqual(shown.sex, .female)
        XCTAssertEqual(shown.dateOfBirth, CalendarDay(year: 1990, month: 5, day: 17),
                       "Plan, Taken: the stored profile has a calendar-day birthday.")
        XCTAssertEqual(shown.heightCm, 168)
        XCTAssertEqual(shown.activity, .light)
    }

    func test_profileWithoutManualTarget_hasNoneOfTheFourNumbers() {
        let shown = PrivateProfile(row(goal: .lose, targetWeightKg: 60, pacePercent: 15), targets: [])

        XCTAssertNil(shown.manualDailyKcal, "Design 4.1: the manual target is all four fields or none.")
        XCTAssertNil(shown.manualMacrosG, "Without manual calories there are no manual macros either.")
        XCTAssertNil(shown.targetHistory, "A profile without recorded targets has no history.")
    }

    func test_profileWithManualTarget_carriesAllFourNumbers() {
        var stored = row(goal: .lose, targetWeightKg: 60, pacePercent: 15)
        stored.manualTarget = CaloriestStore.DayTarget(kcal: 1800, macros: Macros(protein: 135, fat: 60, carbs: 180))

        let shown = PrivateProfile(stored, targets: [])

        XCTAssertEqual(shown.manualDailyKcal, 1800, "The manual calories are read from the store.")
        XCTAssertEqual(shown.manualMacrosG, MacroTargetsG(protein: 135, fat: 60, carbs: 180),
                       "The manual macros come with the manual calories: all four or none.")
        assertFractionEqual(shown.macroSplit.protein, 0.30)
        assertFractionEqual(shown.macroSplit.fat, 0.30)
        assertFractionEqual(shown.macroSplit.carbs, 0.40)
    }

    func test_manualTarget_neverChangesGoalOrPace() throws {
        var stored = row(goal: .lose, targetWeightKg: 60, pacePercent: 15)
        stored.manualTarget = CaloriestStore.DayTarget(kcal: 1800, macros: Macros(protein: 135, fat: 60, carbs: 180))

        let shown = PrivateProfile(stored, targets: [])

        XCTAssertEqual(shown.goal, .lose, "CLAUDE.md: the manual target never touches goal.")
        try assertFractionEqual(XCTUnwrap(shown.deficitPct), -0.15)
    }
}
