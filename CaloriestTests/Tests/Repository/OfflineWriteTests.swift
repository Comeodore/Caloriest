@preconcurrency import FirebaseFirestore
import XCTest
@testable import Caloriest

@MainActor
final class OfflineWriteTests: OfflineFirestoreTestCase {

    func test_weight_isSavedOffline() async {
        let day = CalendarDay(year: 2026, month: 5, day: 27)
        await assertFinishesOffline("weight") {
            try await WeightRepository(db: self.db).upsert(uid: self.uid, day: day, kg: 70)
        }
        let saved = await cachedData(FirestorePaths.weights(db, uid).document(day.iso))
        XCTAssertEqual(saved?["kg"] as? Double, 70)
    }

    func test_dailyTarget_isSavedOffline() async {
        await assertFinishesOffline("daily target") {
            try await ProfileRepository(db: self.db).updateDailyTarget(
                uid: self.uid,
                dailyKcal: 1900,
                macrosG: MacroTargetsG(protein: 100, fat: 60, carbs: 200),
                macroSplit: .default
            )
        }
        let saved = await cachedData(FirestorePaths.privateProfile(db, uid))
        XCTAssertEqual(saved?["manualDailyKcal"] as? Int, 1900)
    }

    func test_resettingTheDailyTarget_removesOnlyTheManualNumbers() async throws {
        let profile = FirestorePaths.privateProfile(db, uid)
        try profile.setData(from: PrivateProfile.makeMock())
        let repository = ProfileRepository(db: db)
        try await repository.updateDailyTarget(
            uid: uid,
            dailyKcal: 1900,
            macrosG: MacroTargetsG(protein: 100, fat: 60, carbs: 240),
            macroSplit: MacroSplit(protein: 0.2, fat: 0.3, carbs: 0.5)
        )
        await assertFinishesOffline("reset daily target") {
            try await repository.resetDailyTarget(uid: self.uid)
        }

        let saved = try await profile.getDocument(source: .cache).data(as: PrivateProfile.self)
        XCTAssertNil(saved.manualDailyKcal)
        XCTAssertNil(saved.manualMacrosG)
        XCTAssertEqual(saved.macroSplit, .default)
        XCTAssertEqual(saved.targetKg, 75)
        XCTAssertEqual(saved.deficitPct, -0.15)
    }

    func test_recordingATarget_neverCreatesAProfile() async throws {
        ProfileRepository(db: db).recordTarget(
            uid: uid,
            change: TargetHistory.Change(
                firstDay: CalendarDay(year: 2026, month: 12, day: 22),
                target: .calculated(kcal: 1900)
            )
        )

        let stored = try await FirestorePaths.privateProfile(db, uid).parent.getDocuments(source: .cache)
        XCTAssertTrue(stored.documents.isEmpty)
    }

    func test_keepingTheWeight_isSavedOffline_andRemovesTargetPaceAndOwnNumbers() async throws {
        let profile = FirestorePaths.privateProfile(db, uid)
        var stored = PrivateProfile.makeMock()
        stored.manualDailyKcal = 1900
        stored.manualMacrosG = MacroTargetsG(protein: 100, fat: 60, carbs: 240)
        try profile.setData(from: stored)
        let draft = OnboardingDraftViewModel()
        draft.sex = .male
        draft.dateOfBirth = TestDates.dob1970
        draft.heightCm = 176
        draft.activity = .light
        draft.goal = .maintain
        let plan = try XCTUnwrap(UserPlan(draft: draft))

        await assertFinishesOffline("change the plan") {
            ProfileRepository(db: self.db).updatePlan(uid: self.uid, plan: plan, resetsDailyTarget: true)
        }

        let saved = try await profile.getDocument(source: .cache).data(as: PrivateProfile.self)
        XCTAssertEqual(saved.goal, .maintain)
        XCTAssertEqual(saved.activity, .light)
        XCTAssertEqual(saved.heightCm, 176)
        XCTAssertNil(saved.targetKg)
        XCTAssertNil(saved.deficitPct)
        XCTAssertNil(saved.manualDailyKcal)
        XCTAssertNil(saved.manualMacrosG)
    }

    func test_aPlanChange_keepsTheOwnDailyTarget() async throws {
        let profile = FirestorePaths.privateProfile(db, uid)
        var stored = PrivateProfile.makeMock()
        stored.manualDailyKcal = 1900
        try profile.setData(from: stored)
        let editor = PlanEditorViewModel(profile: stored, weightKg: 80, repository: ProfileRepository(db: db))
        editor.draft.targetKg = 72

        let saved = editor.save(uid: uid)

        XCTAssertTrue(saved)
        let read = try await profile.getDocument(source: .cache).data(as: PrivateProfile.self)
        XCTAssertEqual(read.targetKg, 72)
        XCTAssertEqual(read.deficitPct, -0.15)
        XCTAssertEqual(read.manualDailyKcal, 1900)
    }

    func test_recordingATarget_addsTheDay_andKeepsEverythingElse() async throws {
        let profile = FirestorePaths.privateProfile(db, uid)
        let first = CalendarDay(year: 2026, month: 12, day: 10)
        let second = CalendarDay(year: 2026, month: 12, day: 22)
        var stored = PrivateProfile.makeMock()
        stored.targetHistory = TargetHistory([first: .calculated(kcal: 2380)])
        try profile.setData(from: stored)

        ProfileRepository(db: db).recordTarget(
            uid: uid,
            change: TargetHistory.Change(firstDay: second, target: .calculated(kcal: 1900))
        )

        let saved = try await profile.getDocument(source: .cache).data(as: PrivateProfile.self)
        XCTAssertEqual(
            saved.targetHistory,
            TargetHistory([first: .calculated(kcal: 2380), second: .calculated(kcal: 1900)])
        )
        XCTAssertEqual(saved.targetKg, 75)
        XCTAssertEqual(saved.deficitPct, -0.15)
    }

    func test_onboarding_isSavedOffline() async {
        let today = CalendarDay(year: 2026, month: 5, day: 27)
        await assertFinishesOffline("onboarding") {
            try await ProfileRepository(db: self.db).commitOnboarding(
                uid: self.uid, displayName: "Ann", profile: .makeMock(), currentWeightKg: 80, today: today
            )
        }
        let user = await cachedData(FirestorePaths.userDoc(db, uid))
        let weight = await cachedData(FirestorePaths.weights(db, uid).document(today.iso))
        XCTAssertEqual(user?["profileComplete"] as? Bool, true)
        XCTAssertEqual(weight?["kg"] as? Double, 80)
    }

    func test_diaryEdit_isSavedOffline() async {
        seedEntry(id: "e1")
        await assertFinishesOffline("diary edit") {
            try await DiaryRepository(db: self.db).updateEntry(
                id: "e1", meal: .dinner, grams: 55, cachedMacros: self.macros, name: "Oats", brand: nil, uid: self.uid
            )
        }
        let saved = await cachedData(FirestorePaths.diary(db, uid).document("e1"))
        XCTAssertEqual(saved?["grams"] as? Double, 55)
        XCTAssertEqual(saved?["meal"] as? String, "dinner")
    }

    func test_diaryDelete_isAppliedOffline() async throws {
        seedEntry(id: "e1")
        await assertFinishesOffline("diary delete") {
            try await DiaryRepository(db: self.db).deleteEntry(id: "e1", uid: self.uid)
        }
        let left = try await cachedDocuments(FirestorePaths.diary(db, uid))
        XCTAssertTrue(left.isEmpty)
    }

    func test_cart_isLoggedOffline_andReusesTheProductInTheLibrary() async throws {
        seedFood(id: "f1", barcode: "00000000000017")
        seedFood(id: "f2", slug: "oats-2")
        await assertFinishesOffline("cart") {
            try await FoodRepository(db: self.db).commitCart(
                items: [
                    self.cartItem(.remoteFood(slug: "oats-1", barcode: "00000000000017", source: .zakaz)),
                    self.cartItem(.remoteFood(slug: "oats-2", barcode: nil, source: .zakaz)),
                    self.cartItem(.remoteFood(slug: "oats-3", barcode: nil, source: .zakaz))
                ],
                uid: self.uid
            )
        }
        let foods = try await cachedDocuments(FirestorePaths.foods(db, uid))
        let entries = try await cachedDocuments(FirestorePaths.diary(db, uid))
        XCTAssertEqual(foods.count, 3, "Only the third product is new")
        XCTAssertEqual(entries.count, 3)
    }

    func test_productRename_isAppliedOffline_toTheProductAndItsEntries() async {
        seedFood(id: "f1")
        seedEntry(id: "e1", foodId: "foods/f1")
        await assertFinishesOffline("rename") {
            try await FoodRepository(db: self.db).applyIdentityEdit(
                foodIdPath: "foods/f1", name: "Porridge", brand: "Mill", uid: self.uid
            )
        }
        let food = await cachedData(FirestorePaths.foods(db, uid).document("f1"))
        let entry = await cachedData(FirestorePaths.diary(db, uid).document("e1"))
        XCTAssertEqual(food?["name"] as? String, "Porridge")
        XCTAssertEqual(entry?["name"] as? String, "Porridge")
        XCTAssertEqual(entry?["brand"] as? String, "Mill")
    }

    func test_portionEdit_andProductDelete_areAppliedOffline() async {
        seedFood(id: "f1")
        let repository = FoodRepository(db: db)
        await assertFinishesOffline("portion") {
            try await repository.updateDefaultServing(foodIdPath: "foods/f1", grams: 42, uid: self.uid)
        }
        let food = await cachedData(FirestorePaths.foods(db, uid).document("f1"))
        XCTAssertEqual(food?["defaultServingG"] as? Double, 42)
        await assertFinishesOffline("product delete") {
            try await repository.deleteFood(foodId: "f1", uid: self.uid)
        }
        let deleted = await cachedData(FirestorePaths.foods(db, uid).document("f1"))
        XCTAssertNil(deleted)
    }

    func test_weightOfToday_isKnownAtOnce() async throws {
        let repository = WeightRepository(db: db)
        let today = CalendarDay(year: 2026, month: 5, day: 27)
        try await repository.upsert(uid: uid, day: today, kg: 70)

        let logged = await repository.hasWeight(uid: uid, day: today)
        let dayBefore = await repository.hasWeight(uid: uid, day: CalendarDay(year: 2026, month: 5, day: 26))

        XCTAssertTrue(logged)
        XCTAssertFalse(dayBefore)
    }

    func test_recipe_isSavedImportedAndDeletedOffline() async throws {
        let repository = DishRepository(db: db)
        await assertFinishesOffline("recipe save") {
            try await repository.saveDishUpsertingIngredients(dish: .makeMock(id: "d1"), history: [], uid: self.uid)
        }
        let saved = await cachedData(FirestorePaths.dishes(db, uid).document("d1"))
        XCTAssertEqual(saved?["name"] as? String, "Mock Dish")
        await assertFinishesOffline("recipe import") {
            _ = try await repository.importDishes([.makeMock(id: nil, name: "Soup")], uid: self.uid)
        }
        await assertFinishesOffline("recipe delete") {
            try await repository.deleteDish(id: "d1", uid: self.uid) {}
        }
        let left = try await cachedDocuments(FirestorePaths.dishes(db, uid))
        XCTAssertEqual(left.map { $0.data()["name"] as? String }, ["Soup"])
    }
}
