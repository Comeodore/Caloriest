import CaloriestStore
import XCTest
@testable import Caloriest

@MainActor
final class OfflineDayJourneyTests: JourneyTestCase {

    private let milk = CachedMacros(kcal: 52, p: 2.9, f: 2.5, c: 4.7)
    private let bread = CachedMacros(kcal: 250, p: 8, f: 3, c: 48)

    private func addMilkAndBread(in data: LocalData) async throws {
        let ownBread = try await cartItem(unwrapped(data.value(.libraryFoods).first { $0.name == "Bread" }))
        let shopMilk = CartItem.food(.makeMockRemote(
            slug: "silpo:milk", barcode: "4820000000017", source: .silpo, name: "Milk", per100g: milk, defaultServingG: nil
        ))
        await add([(shopMilk, "200"), (ownBread, "50")], to: .breakfast, on: today, in: data)
    }

    private func logWeight(_ kg: String, in data: LocalData) async {
        let weight = WeightLogViewModel(initialKg: 80, day: today, repository: WeightRepository(data: data))
        weight.setText(kg)
        let isSaved = await weight.save(uid: uid)
        XCTAssertTrue(isSaved, "The weight is saved without the server.")
    }

    private func assertTheDayIsThere(in data: LocalData, file: StaticString = #filePath, line: UInt = #line) async throws {
        let rows = await entries(on: today, in: data)
        XCTAssertEqual(rows.map(\.name), ["Milk", "Bread"], file: file, line: line)
        XCTAssertEqual(rows.map(\.cachedMacros.kcal), [104, 125], file: file, line: line)
        let remaining = try await remainingKcal(on: today, in: data)
        XCTAssertEqual(remaining, 2121, "The target of the onboarding is 2350, 229 are eaten.", file: file, line: line)
    }

    private func phoneThatLostTheNetwork() async throws -> Phone {
        let phone = try await signedInPhone()
        try await onboardAMan(on: today, in: phone.data)
        _ = try await ownProduct("Bread", per100g: bread, in: phone.data)
        await phone.sync.send()
        await waitUntilNothingWaits(on: phone.data)
        server.isReachable(false)
        phone.sync.networkChanged(isOnline: false)
        return phone
    }

    private func assertTheServerGotTheDayOnce(after known: Int, file: StaticString = #filePath, line: UInt = #line) {
        let sent = server.changes.dropFirst(known)
        XCTAssertEqual(sent.map { $0.inserts[.diaryEntries]?.count ?? 0 }, [2, 0], "One cart, then one weight.", file: file, line: line)
        XCTAssertEqual(server.rows(.diaryEntries).count, 2, file: file, line: line)
        XCTAssertEqual(server.rows(.weights).map { $0["kg"] }, [.number(79.4)], file: file, line: line)
    }

    func test_dayLoggedOffline_isThereAtOnce_andReachesTheServerOnce_whenTheNetworkReturns() async throws {
        let phone = try await phoneThatLostTheNetwork()
        let known = server.changes.count

        try await addMilkAndBread(in: phone.data)
        await logWeight("79.4", in: phone.data)
        await phone.sync.send()

        try await assertTheDayIsThere(in: phone.data)
        let waiting = await phone.data.value(.unsentChanges)
        XCTAssertEqual(waiting, 2, "The cart and the weight wait for the network.")
        XCTAssertEqual(server.changes.count, known)

        server.isReachable(true)
        phone.sync.networkChanged(isOnline: true)
        await waitUntilNothingWaits(on: phone.data)

        assertTheServerGotTheDayOnce(after: known)
        phone.sync.stop()
        try await assertTheDayIsThere(in: relaunched(phone.data))
    }

    func test_dayLoggedOffline_survivesAKilledApp_andIsSentAtTheNextLaunch() async throws {
        let phone = try await phoneThatLostTheNetwork()
        let known = server.changes.count
        try await addMilkAndBread(in: phone.data)
        await logWeight("79.4", in: phone.data)
        phone.sync.stop()

        let reopened = try relaunched(phone.data)

        try await assertTheDayIsThere(in: reopened)
        server.isReachable(true)
        _ = await startSync(of: reopened)
        await waitUntilNothingWaits(on: reopened)
        assertTheServerGotTheDayOnce(after: known)
        try await assertTheDayIsThere(in: reopened)
    }

    func test_entryTheServerRefuses_disappearsWithAMessage_andLaterChangesStillArrive() async throws {
        let phone = try await signedInPhone()
        try await onboardAMan(on: today, in: phone.data)
        let ownBread = try await ownProduct("Bread", per100g: bread, in: phone.data)
        server.refuses { $0.inserts[.foods]?.contains { $0["name"] == .text("Halva") } == true }
        let halva = CartItem.food(.makeMockRemote(slug: "silpo:halva", name: "Halva"))
        await add([(halva, "100")], to: .snacks, on: today, in: phone.data)
        try await add([(cartItem(ownBread), "50")], to: .breakfast, on: today, in: phone.data)
        await logWeight("79.4", in: phone.data)
        let before = await entries(on: today, in: phone.data)
        XCTAssertEqual(before.map(\.name), ["Halva", "Bread"], "Until the server answers, both are in the diary.")

        await phone.sync.send()

        await waitUntilNothingWaits(on: phone.data)
        let rows = await entries(on: today, in: phone.data)
        XCTAssertEqual(rows.map(\.name), ["Bread"])
        XCTAssertEqual(WriteFailureCenter.shared.current, .diary, "The banner says that a change in the diary was undone.")
        XCTAssertEqual(server.rows(.diaryEntries).map { $0["kcal"] }, [.number(125)])
        XCTAssertEqual(server.rows(.weights).map { $0["kg"] }, [.number(79.4)])
    }
}
