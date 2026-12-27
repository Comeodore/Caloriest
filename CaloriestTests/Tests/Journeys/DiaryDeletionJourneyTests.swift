import CaloriestStore
import XCTest
@testable import Caloriest

@MainActor
final class DiaryDeletionJourneyTests: JourneyTestCase {

    func test_deletedEntry_leavesTheDiaryAndTheServer_andAnUndoneOneStays() async throws {
        let phone = try await signedInPhone()
        let bread = try await ownProduct("Bread", per100g: CachedMacros(kcal: 250, p: 8, f: 3, c: 48), in: phone.data)
        let soup = try await ownProduct("Soup", per100g: CachedMacros(kcal: 60, p: 3, f: 2, c: 7), in: phone.data)
        try await add([(cartItem(bread), "50"), (cartItem(soup), "300")], to: .lunch, on: today, in: phone.data)
        await phone.sync.send()
        let rows = await entries(on: today, in: phone.data)
        let breadRow = try unwrapped(rows.first { $0.name == "Bread" })
        let soupRow = try unwrapped(rows.first { $0.name == "Soup" })
        let coordinator = DiaryDeletionCoordinator()
        let diary = DiaryRepository(data: phone.data)

        coordinator.scheduleDeletion(of: soupRow, foodName: "Soup", repo: diary, uid: uid, window: .milliseconds(100))
        try coordinator.undo(entryId: unwrapped(soupRow.id))
        coordinator.scheduleDeletion(of: breadRow, foodName: "Bread", repo: diary, uid: uid, window: .milliseconds(200))
        await pollUntil(timeout: 5) { coordinator.pending.isEmpty }

        let left = await entries(on: today, in: phone.data)
        XCTAssertEqual(left, [soupRow])
        await phone.sync.send()
        await waitUntilNothingWaits(on: phone.data)
        XCTAssertEqual(server.rows(.diaryEntries).map { $0["kcal"] }, [.number(180)], "The server keeps the soup only.")
        let library = await phone.data.value(.libraryFoods)
        XCTAssertEqual(library.map(\.name), ["Bread", "Soup"], "Only the entry is gone, the product stays.")
    }
}
