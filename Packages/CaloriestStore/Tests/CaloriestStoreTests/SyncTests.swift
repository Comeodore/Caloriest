@testable import CaloriestStore
import GRDB
import XCTest

class SyncTests: StoreTestCase {

    private let data = SyntheticData().dataset

    func testTheQueueSurvivesAKillAndIsSentInOrder() async throws {
        try await signIn()
        network.goOffline(true)
        try await log(addProduct("Milk"))
        let stopped = try await client.sendChanges()
        XCTAssertEqual(stopped.stop, .unavailable)
        let before = try await local()
        let queued = try await queue()
        try killAndReopen()
        let after = try await local()
        let reopened = try await queue()
        XCTAssertEqual(before, after)
        XCTAssertEqual(queued, reopened)
        network.goOffline(false)
        try await client.sendChanges()
        XCTAssertEqual(network.changes.suffix(2).map(\.id), queued.map(\.id.wire))
        XCTAssertEqual(network.changes.suffix(2).map(\.baseRevision), [0, 1])
        try await syncAndCompare()
    }

    func testALostAnswerIsRepeatedWithTheSameIdAndAppliedOnce() async throws {
        try await signIn()
        try await log(addProduct("Milk"))
        network.plan(nil, .answerLost, .requestLost, .sentTwice)
        let expected = [SyncReport(stop: .unavailable, expectsEmoji: true), SyncReport(stop: .unavailable), SyncReport(stop: .finished)]
        for (run, expected) in expected.enumerated() {
            try killAndReopen()
            let report = try await client.sendChanges()
            XCTAssertEqual(report, expected, "run \(run + 1): only the first one applies the product, which has no emoji and no picture")
        }
        XCTAssertEqual(Set(network.changes.map(\.id)).count, 2)
        let copy = try await assertPhoneEqualsServer()
        XCTAssertEqual(copy.revision, 2)
    }

    func testARepeatOfAChangeThatTheCopyAlreadyHoldsIsTakenOut() async throws {
        try await signIn()
        _ = try await addProduct("Applied")
        let old = try copyOfTheFile()
        try await setWeightOnTheServer(70)
        try await client.sendChanges()
        try putBack(old)
        let sent = network.changes.count

        let state = try await state()
        XCTAssertEqual(state?.knownRevision, 0)
        let report = try await client.sendChanges()
        XCTAssertEqual(report, SyncReport(stop: .finished, undone: [], expectsEmoji: true))
        XCTAssertEqual(network.changes.count - sent, 1, "applied at 2 while 0 is known: a download, which holds the change")
        let copy = try await assertPhoneEqualsServer()
        XCTAssertEqual(copy.revision, 2)
        let library = try await store.read(.library())
        XCTAssertEqual(library.map(\.food.name), ["Applied"])
    }

    func testAnOldFileThatRepeatsAChangeDoesNotUndoWhatCameAfterIt() async throws {
        try await signIn()
        try await store.saveWeight(80, on: today)
        let old = try copyOfTheFile()
        try await client.sendChanges()
        try await setWeightOnTheServer(70)
        try putBack(old)
        let sent = network.changes.count
        let report = try await client.refresh()
        XCTAssertEqual(report, SyncReport(stop: .finished, undone: []))
        XCTAssertEqual(network.changes.count - sent, 1)
        let weight = try await store.read(.latestWeight())
        XCTAssertEqual(weight?.kg, 70)
        try await assertPhoneEqualsServer()
    }

    func testARepeatOfAChangeAppliedAfterWritesThisPhoneHasNotSeen() async throws {
        try await signIn()
        try await store.saveWeight(80, on: today)
        let old = try copyOfTheFile()
        _ = try await writeOnTheServer(inserts: [.foods: [product("Theirs").food(id: UUID(), inLibrary: true, createdAt: Instant(clock.next())).wire()]])
        try await client.sendChanges()
        try await setWeightOnTheServer(70)
        try putBack(old)
        let requests = network.requests.count
        let report = try await client.sendChanges()
        XCTAssertEqual(report, SyncReport(stop: .finished, undone: []))
        XCTAssertEqual(network.requests.count - requests, 3, "applied at 2 while 0 is known: download, then the repeat")
        let weight = try await store.read(.latestWeight())
        XCTAssertEqual(weight?.kg, 70)
        try await assertPhoneEqualsServer()
    }

    func testAPhoneThatIsBehindReplaysItsQueueOverAFreshCopy() async throws {
        try await signIn(with: data)
        let day = try await store.read(.day(today))
        let kept = day[0].entry
        let gone = day[1].entry
        try await store.editEntry(kept.id, meal: .snacks, grams: 11, nutrition: nutrition(11))
        try await store.editEntry(gone.id, meal: .snacks, grams: 12, nutrition: nutrition(12))
        try await log(addProduct("New"))
        try await writeOnTheServer(deletes: [.diaryEntries: [gone.id.wire]])
        try await setWeightOnTheServer(70)

        let report = try await client.sendChanges()
        XCTAssertEqual(report, SyncReport(stop: .finished, undone: [.diary], expectsEmoji: true))
        let after = try await store.read(.day(today))
        let weight = try await store.read(.latestWeight())
        XCTAssertNil(after.first { $0.id == gone.id })
        XCTAssertEqual(after.first { $0.id == kept.id }?.entry.grams, 11)
        XCTAssertEqual(after.last?.name, "New")
        XCTAssertEqual(weight?.kg, 70)
        try await assertPhoneEqualsServer()
    }

    func testAProductTheServerRemovedComesBackHiddenForAWaitingEntry() async throws {
        try await signIn()
        let id = try await addProduct("Milk")
        try await client.sendChanges()
        try await log(id)
        try await writeOnTheServer(deletes: [.foods: [id.wire]])
        let report = try await client.sendChanges()
        XCTAssertEqual(report, SyncReport(stop: .finished, undone: [], expectsEmoji: true))
        let day = try await store.read(.day(today))
        let library = try await store.read(.library())
        XCTAssertEqual(day.map(\.name), ["Milk"])
        XCTAssertEqual(library, [])
        try await assertPhoneEqualsServer()
    }

    func testAnOldFileWhoseProductWasDeletedSinceKeepsTheEntryMadeOfIt() async throws {
        try await signIn()
        let id = try await addProduct("Milk")
        try await log(id)
        let old = try copyOfTheFile()
        try await setWeightOnTheServer(70)
        network.plan(nil, nil, nil, .requestLost)
        _ = try await client.sendChanges()
        try await writeOnTheServer(deletes: [.foods: [id.wire]])
        try putBack(old)
        let report = try await client.sendChanges()
        XCTAssertEqual(report, SyncReport(stop: .finished, undone: [], expectsEmoji: true))
        let day = try await store.read(.day(today))
        let product = try await store.read(.product(id))
        XCTAssertEqual(day.map(\.name), ["Milk"])
        XCTAssertEqual(product?.inLibrary, false)
        try await assertPhoneEqualsServer()
    }

    func testAProductDeletedOnBothSidesIsBroughtBackForAnEditMadeBeforeThat() async throws {
        try await signIn()
        let old = try await addProduct("Old")
        let new = try await addProduct("New")
        let soup = try await store.saveRecipe(RecipeDraft(name: "Soup", ingredients: [.init(item: .product(old), grams: 50)]))
        try await client.sendChanges()

        try await store.saveRecipe(RecipeDraft(id: soup, name: "Soup", cookedWeightG: 700, ingredients: [.init(item: .product(old), grams: 60)]))
        try await store.saveRecipe(RecipeDraft(id: soup, name: "Soup", cookedWeightG: 700, ingredients: [.init(item: .product(new), grams: 60)]))
        try await store.removeProduct(old)
        let gone = try await store.read(.product(old))
        XCTAssertNil(gone)
        try await writeOnTheServer(
            updates: [.recipes: [["id": .text(soup.wire), "ingredients": .list([
                ["id": .text(UUID().wire), "foodId": .text(new.wire), "grams": .number(1)]
            ])]]],
            deletes: [.diaryEntries: []]
        )
        try await writeOnTheServer(deletes: [.foods: [old.wire]])
        let report = try await client.sendChanges()
        XCTAssertEqual(report, SyncReport(stop: .finished, undone: [], expectsEmoji: true))
        let card = try await store.read(.recipe(soup))
        XCTAssertEqual(card?.recipe.cookedWeightG, 700)
        XCTAssertEqual(card?.lines.map(\.food.name), ["New"])
        try await assertPhoneEqualsServer()
    }

    func testADeletedProductThatTheServerUsesMeanwhileIsHidden() async throws {
        try await signIn()
        let id = try await addProduct("Milk")
        try await client.sendChanges()
        try await store.removeProduct(id)
        let entry = DiaryEntry(
            id: UUID(), day: today, meal: .lunch, foodId: id, recipeId: nil, grams: 10, kcal: 10,
            proteinG: nil, fatG: nil, carbsG: nil, createdAt: Instant(clock.next())
        )
        try await writeOnTheServer(inserts: [.diaryEntries: [entry.wire()]])
        let report = try await client.sendChanges()
        XCTAssertEqual(report, SyncReport(stop: .finished, undone: []))
        let product = try await store.read(.product(id))
        XCTAssertEqual(product?.inLibrary, false)
        try await assertPhoneEqualsServer()
    }

    func testASecondLibraryProductWithTheSameBarcodeIsSavedHidden() async throws {
        try await signIn()
        try await log(addProduct("Mine", barcode: "4820000000001"))
        let other = product("Theirs", barcode: "4820000000001").food(id: UUID(), inLibrary: true, createdAt: Instant(clock.next()))
        try await writeOnTheServer(inserts: [.foods: [other.wire()]])
        let report = try await client.sendChanges()
        XCTAssertEqual(report, SyncReport(stop: .finished, undone: [], expectsEmoji: true))
        let library = try await store.read(.library())
        let day = try await store.read(.day(today))
        XCTAssertEqual(library.map(\.food.name), ["Theirs"])
        XCTAssertEqual(day.map(\.name), ["Mine"])
        try await assertPhoneEqualsServer()
    }

    func testARefusedChangeIsUndoneTogetherWithWhatStoodOnIt() async throws {
        try await signIn()
        let kept = try await addProduct("Kept")
        try await client.sendChanges()
        let requests = network.requests.count

        let refused = try await addProduct(" ")
        let entry = try await log(refused)
        try await store.editEntry(entry, meal: .dinner, grams: 5, nutrition: nutrition(5))
        try await log(kept, grams: 77)
        try await store.saveWeight(80, on: today)

        let report = try await client.sendChanges()
        XCTAssertEqual(report, SyncReport(stop: .finished, undone: [.product, .diary, .diary]))
        XCTAssertEqual(network.requests.count - requests, 3, "a refusal needs no download")
        let day = try await store.read(.day(today))
        let weight = try await store.read(.latestWeight())
        XCTAssertEqual(day.map(\.entry.grams), [77])
        XCTAssertEqual(weight?.kg, 80)
        try await assertPhoneEqualsServer()
    }

    func testABadEditOfARemovedProductDoesNotSpoilTheEntryThatBringsItBack() async throws {
        try await signIn()
        let id = try await addProduct("Milk")
        try await client.sendChanges()
        try await store.renameProduct(id, name: " ", brand: nil)
        try await log(id)
        try await writeOnTheServer(deletes: [.foods: [id.wire]])
        let report = try await client.sendChanges()
        XCTAssertEqual(report, SyncReport(stop: .finished, undone: [.product], expectsEmoji: true))
        let day = try await store.read(.day(today))
        XCTAssertEqual(day.map(\.name), ["Milk"])
        try await assertPhoneEqualsServer()
    }

    func testARecipeEditOnTopOfARefusedOneIsKept() async throws {
        try await signIn()
        let bread = try await addProduct("Bread")
        let id = try await store.saveRecipe(RecipeDraft(name: "Toast", ingredients: [.init(item: .product(bread), grams: 50)]))
        try await client.sendChanges()
        let saved = try await store.read(.recipe(id))
        let first = try XCTUnwrap(saved?.lines.first?.id)
        try await store.saveRecipe(RecipeDraft(id: id, name: " ", ingredients: [
            .init(item: .product(bread), grams: 1), .init(id: first, item: .product(bread), grams: 50)
        ]))
        try await store.saveRecipe(RecipeDraft(id: id, name: "Better", ingredients: [
            .init(item: .product(bread), grams: 9), .init(id: first, item: .product(bread), grams: 50)
        ]))
        let report = try await client.sendChanges()
        XCTAssertEqual(report, SyncReport(stop: .finished, undone: [.recipe], expectsEmoji: true))
        let after = try await store.read(.recipe(id))
        XCTAssertEqual(after?.recipe.name, "Better")
        XCTAssertEqual(after?.lines.map(\.ingredient.grams), [9, 50])
        try await assertPhoneEqualsServer()
    }

    func testARecipeWhosePhotoIsLostIsSentWithoutItUnderANewId() async throws {
        try await signIn()
        let bread = try await addProduct("Bread")
        try await store.saveRecipe(RecipeDraft(name: "Toast", photoId: "lost", ingredients: [.init(item: .product(bread), grams: 50)]))
        let report = try await client.sendChanges()
        XCTAssertEqual(report, SyncReport(stop: .finished, undone: [], expectsEmoji: true))
        let recipes = try await store.read(.recipes())
        XCTAssertEqual(recipes.map(\.recipe.name), ["Toast"])
        XCTAssertNil(recipes[0].recipe.photoId)
        XCTAssertEqual(Set(network.changes.map(\.id)).count, 3)
        try await assertPhoneEqualsServer()
    }

    func testAfterARestoreAPhoneThatIsAheadGivesItsCopyBackAndThenItsQueue() async throws {
        try await signIn()
        try await store.saveWeight(80, on: today)
        try await client.sendChanges()
        let restore = try await makeBackup()
        try await log(addProduct("After the backup"))
        try await client.sendChanges()
        _ = try await addProduct("Waiting")
        let before = try await local()
        try await restore()

        let requests = network.requests.count
        let report = try await client.sendChanges()
        XCTAssertEqual(report, SyncReport(stop: .finished, undone: [], expectsEmoji: true))
        guard case let .giveBack(body) = network.requests[requests + 1] else { return XCTFail("the copy was not given back") }
        XCTAssertFalse(String(decoding: body, as: UTF8.self).contains("Waiting"))
        XCTAssertEqual(network.requests.count - requests, 3)
        let after = try await local()
        XCTAssertEqual(before, after)
        try await assertPhoneEqualsServer()
    }

    func testAfterARestoreAPhoneThatIsNotAheadDownloads() async throws {
        try await signIn()
        _ = try await addProduct("Known")
        try await client.sendChanges()
        _ = try await addProduct("Waiting")
        try await setWeightOnTheServer(70)
        _ = try await server.startNewEpoch()
        let requests = network.requests.count
        let report = try await client.sendChanges()
        XCTAssertEqual(report, SyncReport(stop: .finished, undone: [], expectsEmoji: true))
        XCTAssertFalse(network.requests.dropFirst(requests).contains { if case .giveBack = $0 { true } else { false } })
        let library = try await store.read(.library())
        let weight = try await store.read(.latestWeight())
        XCTAssertEqual(library.map(\.food.name).sorted(), ["Known", "Waiting"])
        XCTAssertEqual(weight?.kg, 70)
        try await assertPhoneEqualsServer()
    }

    func testACopyIsNotGivenBackOverSomethingWrittenAfterTheRestore() async throws {
        try await signIn()
        let restore = try await makeBackup()
        for number in 0..<3 {
            _ = try await addProduct("P\(number)")
        }
        try await client.sendChanges()
        try await store.saveWeight(80, on: today.adding(days: -1))
        try await restore()
        let server = try XCTUnwrap(server)
        var foreign = Change()
        foreign.inserts[.weights] = [["day": .text(today.iso), "kg": .number(70)]]
        network.afterNextAnswer { [foreign] in _ = try await server.write(foreign) }

        let requests = network.requests.count
        let report = try await client.sendChanges()
        XCTAssertEqual(report, SyncReport(stop: .finished, undone: []))
        XCTAssertEqual(network.requests.count - requests, 4, "change, copy refused, download, change")
        let weights = try await store.read(.weights())
        let library = try await store.read(.library())
        XCTAssertEqual(weights.map(\.kg), [80, 70])
        XCTAssertEqual(library, [])
        try await assertPhoneEqualsServer()
    }

    func testAServerRestoredWithoutANewEpochStopsTheSyncAndNothingIsLost() async throws {
        try await signIn()
        _ = try await addProduct("Sent")
        try await client.sendChanges()
        _ = try await addProduct("Waiting")
        let before = try await local()
        let queued = try await queue()
        _ = try await server.reset()
        for _ in 0..<2 {
            let report = try await client.refresh()
            XCTAssertEqual(report, SyncReport(stop: .serverBehind, undone: []))
        }
        let requests = network.requests.count
        _ = try await client.refresh()
        XCTAssertEqual(network.requests.count, requests, "no request until the next start")
        let after = try await local()
        let left = try await queue()
        XCTAssertEqual(before, after)
        XCTAssertEqual(queued, left)
        _ = try await server.startNewEpoch()
        try killAndReopen()
        try await syncAndCompare()
    }

    func testAnEndedSessionKeepsEverythingUntilTheNextSignIn() async throws {
        try await signIn()
        _ = try await addProduct("Sent")
        try await client.sendChanges()
        _ = try await addProduct("Waiting")
        let before = try await local()
        try await server.signOut(token: account.token)
        let report = try await client.refresh()
        XCTAssertEqual(report, SyncReport(stop: .signInNeeded, undone: []))
        let requests = network.requests.count
        _ = try await client.refresh()
        XCTAssertEqual(network.requests.count, requests, "no request without a session")
        let after = try await local()
        XCTAssertEqual(before, after)
        _ = try await server.startNewEpoch()
        try await client.use(account.session, appleSub: "test")
        try await syncAndCompare()
    }

    func testADeletedAccountErasesTheCopy() async throws {
        try await signIn(with: data)
        _ = try await addProduct("Waiting")
        try await server.deleteAccount(token: account.token)
        let report = try await client.refresh()
        XCTAssertEqual(report.stop, .accountDeleted)
        let left = try await local()
        let unsent = try await unsent()
        let gate = try await store.read(.launchGate())
        XCTAssertEqual(left, Dataset())
        XCTAssertEqual(unsent, 0)
        XCTAssertEqual(gate, .notDownloadedYet)
    }

    func testWhatIsSavedDuringADownloadStaysOnTopOfIt() async throws {
        try await signIn(with: data)
        try await setWeightOnTheServer(70)
        let store = try XCTUnwrap(store)
        network.afterNextAnswer {
            _ = try await store.saveProduct(NewProduct(name: "Saved meanwhile", per100: .zero))
        }
        let report = try await client.refresh()
        XCTAssertEqual(report, SyncReport(stop: .finished, undone: [], expectsEmoji: true))
        let weight = try await store.read(.latestWeight())
        let found = try await store.read(.search("meanwhile"))
        XCTAssertEqual(weight?.kg, 70)
        XCTAssertEqual(found.count, 1)
        try await assertPhoneEqualsServer()
    }

    func testTwoCallsAtOnceSendEveryChangeOnce() async throws {
        try await signIn()
        for number in 0..<10 {
            _ = try await addProduct("P\(number)")
        }
        let client = try XCTUnwrap(client)
        async let first = client.sendChanges()
        async let second = client.refresh()
        async let third = client.sendChanges()
        _ = try await (first, second, third)
        XCTAssertEqual(network.changes.count, 10)
        try await assertPhoneEqualsServer()
    }

    func testADownloadCanMoveABarcodeFromOneProductToAnother() async throws {
        let foods = data.foods
        try await signIn(with: data)
        let first = foods[1]
        let second = foods[2]
        try await writeOnTheServer(updates: [.foods: [
            ["id": .text(first.id.wire), "barcode": .null],
            ["id": .text(second.id.wire), "barcode": .text(first.barcode ?? "")],
            ["id": .text(foods[3].id.wire), "inLibrary": .bool(false)]
        ]])
        try await writeOnTheServer(updates: [.foods: [
            ["id": .text(first.id.wire), "barcode": .text(second.barcode ?? "")],
            ["id": .text(foods[5].id.wire), "catalogSlug": .text(foods[3].catalogSlug ?? ""), "hasImage": .bool(true)]
        ]])
        let report = try await client.refresh()
        XCTAssertEqual(report.stop, .finished)
        try await assertPhoneEqualsServer()
    }

    func testValuesComeBackExactlyAsTheyWereSent() async throws {
        try await signIn()
        for index in 0..<40 {
            let value = Double(index * 7919 % 9000) / 1000 + Double(index) * 3
            let id = try await store.saveProduct(NewProduct(
                name: "Ім’я \"\(index)\" \\ 🍎\n", brand: "é", per100: Nutrition(kcal: value, macros: Macros(protein: value / 3, fat: 0.1 + 0.2, carbs: 1e-9)),
                servingG: value + 0.05
            ))
            try await log(id, grams: value + 0.07, kcal: value)
        }
        try await syncAndCompare()
        let queued = try await queue()
        XCTAssertEqual(queued, [])
    }
}

final class RealSyncTests: SyncTests {

    override func makeServer() throws -> any TestServer {
        try MirroredServer(real: .fromEnvironment(), fake: FakeServer())
    }
}

final class ClientTests: StoreTestCase {

    private struct Stub: SyncTransport {

        let respond: @Sendable (SyncRequest) -> SyncAnswer

        func answer(to request: SyncRequest, token _: String) async -> SyncAnswer {
            respond(request)
        }
    }

    func testEveryAnswerOfTheTableIsRead() throws {
        let change = SyncRequest.change(Data())
        let download = SyncRequest.download(epoch: nil, knownRevision: nil)
        let rows: [(Int, String, SyncRequest, SyncAnswer)] = [
            (200, #"{"revision": 7}"#, change, .applied(revision: 7)),
            (204, "", download, .unchanged),
            (401, #"{"code": "session_ended"}"#, change, .sessionEnded),
            (401, #"{"code": "invalid_token"}"#, change, .sessionEnded),
            (409, #"{"code": "stale", "revision": 9}"#, change, .stale),
            (409, #"{"code": "epoch_changed", "epoch": "e", "restoredFrom": {"d": 3}}"#, change, .epochChanged(epoch: "e", restoredFrom: ["d": 3])),
            (409, #"{"code": "replace_not_allowed"}"#, .giveBack(Data()), .replaceNotAllowed),
            (409, #"{"code": "server_behind"}"#, download, .serverBehind),
            (410, #"{"code": "account_deleted"}"#, change, .accountDeleted),
            (426, #"{"code": "app_too_old", "oldest": 5}"#, change, .appTooOld(oldest: 5)),
            (426, "", download, .appTooOld(oldest: nil)),
            (503, #"{"code": "unavailable"}"#, change, .unavailable),
            (413, "<html>", change, .refused(reason: "too_large")),
            (422, #"{"code": "refused", "reason": "foods_name_check"}"#, change, .refused(reason: "foods_name_check")),
            (500, #"{"code": "internal"}"#, change, .unavailable),
            (502, "<html>", download, .unavailable),
            (429, "", change, .unavailable),
            (409, #"{"code": "something_new"}"#, change, .unavailable),
            (200, "<html>a hotel's sign-in page</html>", change, .unavailable),
            (200, #"{"revision": 7}"#, download, .unavailable)
        ]
        for (status, body, request, expected) in rows {
            XCTAssertEqual(SyncAnswer(status: status, body: Data(body.utf8), to: request), expected, "\(status) \(body)")
        }
    }

    func testAProductFromAShopThisVersionDoesNotKnowIsReadAndSentBackUnchanged() throws {
        var food = NewProduct(name: "Milk", per100: .zero).food(id: UUID(), inLibrary: true, createdAt: Instant(milliseconds: 0))
        food.source = FoodSource(rawValue: "a_new_shop")
        let row = try food.wire()
        XCTAssertEqual(row["source"], .text("a_new_shop"))
        XCTAssertEqual(try Food(wire: row), food)
    }

    func testASecondRestoreFromAnEvenOlderBackupStillFindsThePhoneAhead() async throws {
        try await signIn()
        try await store.saveWeight(80, on: today)
        try await client.sendChanges()
        let restore = try await makeBackup()
        _ = try await addProduct("First")
        try await client.sendChanges()
        let before = try await local()
        for _ in 0..<2 {
            try await restore()
            let report = try await client.refresh()
            XCTAssertEqual(report, SyncReport(stop: .finished, undone: []))
        }
        let after = try await local()
        XCTAssertEqual(before, after)
        try await assertPhoneEqualsServer()
    }

    func testAnUnavailableServerChangesNothing() async throws {
        try await signIn()
        try await log(addProduct("Milk"))
        let before = try await local()
        let queued = try await queue()
        let broken = try SyncClient(store: XCTUnwrap(store), transport: Stub { _ in .unavailable }, token: account.token)
        let report = try await broken.refresh()
        let after = try await local()
        let left = try await queue()
        XCTAssertEqual(report, SyncReport(stop: .unavailable, undone: []))
        XCTAssertEqual(before, after)
        XCTAssertEqual(queued, left)
    }

    func testAServerThatContradictsItselfDoesNotKeepThePhoneBusy() async throws {
        try await signIn()
        _ = try await addProduct("Milk")
        let count = Counter()
        let answers: [SyncAnswer] = [
            .stale, .applied(revision: 99), .replaceNotAllowed, .epochChanged(epoch: "x", restoredFrom: [:])
        ]
        for answer in answers {
            let mad = try SyncClient(store: XCTUnwrap(store), transport: Stub { _ in
                count.increment()
                return answer
            }, token: account.token)
            let report = try await mad.sendChanges()
            XCTAssertEqual(report.stop, .unavailable)
        }
        XCTAssertLessThan(count.value, 60)
        let unsent = try await unsent()
        XCTAssertEqual(unsent, 1)
    }

    func testARefusedCopyStopsTheSyncAndKeepsEverything() async throws {
        try await signIn()
        _ = try await addProduct("Milk")
        try await client.sendChanges()
        let before = try await local()
        let refusing = try SyncClient(store: XCTUnwrap(store), transport: Stub { request in
            if case .giveBack = request { .refused(reason: "too_large") } else { .epochChanged(epoch: "x", restoredFrom: ["y": 0]) }
        }, token: account.token)
        let report = try await refusing.refresh()
        let after = try await local()
        XCTAssertEqual(report.stop, .copyRefused(reason: "too_large"))
        XCTAssertEqual(before, after)
    }

    func testATokenOfAnotherAccountIsNeverUsed() async throws {
        try await signIn()
        let requests = network.requests.count
        let foreign = "cal_\(UUID().wire.replacingOccurrences(of: "-", with: ""))_x"
        let other = try SyncClient(store: XCTUnwrap(store), transport: network, token: foreign)
        let report = try await other.refresh()
        XCTAssertEqual(report.stop, .signInNeeded)
        XCTAssertEqual(network.requests.count, requests)
    }

    func testAnotherAccountErasesTheCopyOnlyWhenTheServerSaysSo() async throws {
        try await signIn()
        _ = try await addProduct("Milk")
        let before = try await local()
        let sent = try await store.localUser(of: "test")
        let foreign = try await store.localUser(of: "somebody else")
        XCTAssertEqual(sent, LocalUser(id: account.userId))
        XCTAssertNil(foreign)

        let keep = try await store.use(Session(userId: UUID(), token: "t", localCopy: .keep), appleSub: "test")
        let ask = try await store.use(Session(userId: UUID(), token: "t", localCopy: .erase), appleSub: "test")
        let kept = try await local()
        XCTAssertEqual([keep, ask], [.copyIsKept, .unsentChangesOfAnotherAccount])
        XCTAssertEqual(kept, before)
        try await client.sendChanges()
        let use = try await store.use(Session(userId: UUID(), token: "t", localCopy: .erase), appleSub: "test")
        let erased = try await local()
        let unsent = try await unsent()
        XCTAssertEqual(use, .ready)
        XCTAssertEqual(erased, Dataset())
        XCTAssertEqual(unsent, 0)
    }

    @MainActor
    func testTheCopyCanBeErasedWhileAScreenStillObservesIt() async throws {
        try await signIn()
        try await log(addProduct("Milk"))
        let watch = Watch(.day(today), in: store)
        try await store.eraseCopy()
        try await settle()
        XCTAssertEqual(watch.values.map(\.count), [1, 0])
    }
}
