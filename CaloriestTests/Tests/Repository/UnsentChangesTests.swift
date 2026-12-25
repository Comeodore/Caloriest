import CaloriestStore
import os
import XCTest
@testable import Caloriest

@MainActor
final class UnsentChangesTests: LocalStoreTestCase {

    private let logged = CachedMacros(kcal: 250, p: 10, f: 5, c: 40)
    private let day = CalendarDay(year: 2026, month: 12, day: 20)

    private func unsent(_ data: LocalData) async -> Int {
        await data.value(.unsentChanges)
    }

    private func assertGrows(_ counts: [Int], _ message: String, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertGreaterThan(counts.first ?? 0, 0, message, file: file, line: line)
        for (earlier, later) in zip(counts, counts.dropFirst()) {
            XCTAssertGreaterThan(later, earlier, message, file: file, line: line)
        }
    }

    func test_startedStore_hasNothingToSend() async throws {
        let data = try await makeData()

        let waiting = await unsent(data)

        XCTAssertEqual(waiting, 0, "Nothing was saved, so nothing waits.")
    }

    func test_everyKindOfSave_isOnThePhoneAtOnce_andWaitsToBeSent() async throws {
        let data = try await makeData()
        URLProtocolStub.neverAnswer()
        let foods = FoodRepository(data: data)
        var waiting: [Int] = []

        let id = try await foods.saveCustomFood(.makeMock(name: "Apple"), uid: uid)
        await waiting.append(unsent(data))
        try await foods.commitCart(items: [.library(id, grams: 100, logged: logged, day: "2026-12-20")], uid: uid)
        await waiting.append(unsent(data))
        try await WeightRepository(data: data).upsert(uid: uid, day: day, kg: 80)
        await waiting.append(unsent(data))
        try await DishRepository(data: data, images: MockRecipeImageRepository())
            .saveDishUpsertingIngredients(dish: .makeMock(id: nil), history: [], uid: uid)
        await waiting.append(unsent(data))

        assertGrows(waiting, "AC-8/AC-19: after every save more waits to be sent than before it. Got \(waiting).")
        let library = await data.value(.libraryFoods)
        let diary = try await entries(on: "2026-12-20", in: data)
        let weights = await data.value(.weights)
        let recipes = await data.value(.recipes)
        XCTAssertEqual(library.count, 1, "AC-8: without network the product is on screen at once.")
        XCTAssertEqual(diary.count, 1, "AC-8: without network the entry is on screen at once.")
        XCTAssertEqual(weights.count, 1, "AC-8: without network the weight is on screen at once.")
        XCTAssertEqual(recipes.count, 1, "AC-8: without network the recipe is on screen at once.")
    }

    func test_editsAndDeletions_waitToBeSentToo() async throws {
        let data = try await makeData()
        let foods = FoodRepository(data: data)
        let id = try await foods.saveCustomFood(.makeMock(name: "Apple"), uid: uid)
        try await foods.commitCart(items: [.library(id, grams: 100, logged: logged, day: "2026-12-20")], uid: uid)
        let entry = try await unwrapped(entries(on: "2026-12-20", in: data).first?.id)
        var waiting = await [unsent(data)]

        try await foods.applyIdentityEdit(foodIdPath: id, name: "Green apple", brand: nil, uid: uid)
        await waiting.append(unsent(data))
        try await foods.updateDefaultServing(foodIdPath: id, grams: 180, uid: uid)
        await waiting.append(unsent(data))
        try await DiaryRepository(data: data).deleteEntry(id: entry, uid: uid)
        await waiting.append(unsent(data))
        try await foods.deleteFood(foodId: id, uid: uid)
        await waiting.append(unsent(data))

        assertGrows(waiting, "A rename, a serving, a deleted entry and a deleted product each wait to be sent. Got \(waiting).")
    }

    func test_onboardingAndTheDailyTarget_waitToBeSentToo() async throws {
        let data = try await makeData()
        let profiles = ProfileRepository(data: data)
        var waiting: [Int] = []

        try await profiles.commitOnboarding(
            uid: uid,
            displayName: "Anna",
            profile: .makeMock(),
            currentWeightKg: 82,
            today: .today()
        )
        await waiting.append(unsent(data))
        try await profiles.updateDailyTarget(
            uid: uid,
            dailyKcal: 1800,
            macrosG: MacroTargetsG(protein: 135, fat: 60, carbs: 180),
            macroSplit: .default
        )
        await waiting.append(unsent(data))

        assertGrows(waiting, "The profile of the onboarding and a manual target each wait to be sent. Got \(waiting).")
    }

    func test_afterARelaunch_theSavedRowIsThereOnce_andStillWaitsToBeSent() async throws {
        let data = try await makeData()
        let foods = FoodRepository(data: data)
        let id = try await foods.saveCustomFood(.makeMock(name: "Apple"), uid: uid)
        try await foods.commitCart(items: [.library(id, grams: 100, logged: logged, day: "2026-12-20")], uid: uid)
        let waitingBefore = await unsent(data)

        let again = try relaunched(data)

        let diary = try await entries(on: "2026-12-20", in: again)
        let library = await again.value(.libraryFoods)
        let waitingAfter = await unsent(again)
        XCTAssertEqual(diary.map(\.grams), [100], "AC-9: killed right after a save, the row is there once after the relaunch.")
        XCTAssertEqual(library.map(\.id), [id], "The product is there once too.")
        XCTAssertGreaterThan(waitingBefore, 0)
        XCTAssertEqual(waitingAfter, waitingBefore, "AC-9: what was not sent before the kill still waits, once.")
    }

    func test_aSave_doesNotWaitForTheServer() async throws {
        let data = try await makeData(started: false, timeout: 60)
        let userId = UUID()
        let token = "cal_\(userId.uuidString.replacingOccurrences(of: "-", with: ""))_\(String(repeating: "k", count: 43))"
        try await data.sync.use(Session(userId: userId, token: token), appleSub: "001234.apple-user")
        let answer = DispatchSemaphore(value: 0)
        URLProtocolStub.setHandler { request in
            guard let url = request.url else { throw URLError(.badURL) }
            _ = answer.wait(timeout: .now() + 30)
            return (URLProtocolStub.makeResponse(statusCode: 503, url: url), Data("{}".utf8))
        }
        let serverHasAnswered = OSAllocatedUnfairLock(initialState: false)
        let sync = Task {
            _ = try? await data.sync.sendChanges()
            serverHasAnswered.withLock { $0 = true }
        }
        await pollUntil(timeout: 10) { URLProtocolStub.captured().count == 1 }

        try await FoodRepository(data: data).saveCustomFood(.makeMock(name: "Apple"), uid: uid)

        XCTAssertFalse(serverHasAnswered.withLock { $0 },
                       "CLAUDE.md: a write is finished when the phone has it; no screen awaits the server.")
        XCTAssertEqual(URLProtocolStub.captured().count, 1, "The repository itself never calls the server for a save.")
        let library = await data.value(.libraryFoods)
        XCTAssertEqual(library.map(\.name), ["Apple"], "The product is on the phone while the server is still silent.")
        answer.signal()
        await sync.value
    }
}
