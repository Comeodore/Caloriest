import CaloriestStore
import os
import XCTest
@testable import Caloriest

@MainActor
final class SyncSchedulerEmojiTests: LocalStoreTestCase {

    private nonisolated struct Server {
        static let tables = ["foods", "recipes", "profiles", "dailyTargets", "weights", "diaryEntries"]

        var pick: String?
        var revision = 0
        var changes: [Data] = []
        var isChoosing = false

        mutating func apply(_ body: Data) throws -> (Int, Data) {
            let change = try JSONSerialization.jsonObject(with: body) as? [String: Any]
            guard change?["baseRevision"] as? Int == revision else { throw URLError(.cannotParseResponse) }
            changes.append(body)
            revision += 1
            let leavesAnEmoji = Self.inserts(of: body).contains { table, rows in
                rows.contains { Self.isLeftToTheServer($0, in: table) }
            }
            isChoosing = isChoosing || (pick != nil && leavesAnEmoji)
            return (200, Data(#"{"revision":\#(revision)}"#.utf8))
        }

        mutating func download(known: Int?) throws -> (Int, Data) {
            if isChoosing {
                revision += 1
                isChoosing = false
            }
            if known == revision { return (204, Data()) }
            var data = Dictionary(uniqueKeysWithValues: Self.tables.map { ($0, [[String: Any]]()) })
            for body in changes {
                for (table, rows) in Self.inserts(of: body) {
                    data[table, default: []] += rows.map { chosen(for: $0, in: table) }
                }
            }
            let copy: [String: Any] = [
                "epoch": "the-epoch-of-the-emoji-tests",
                "revision": revision,
                "lineage": [String: Int](),
                "data": data
            ]
            return try (200, JSONSerialization.data(withJSONObject: copy))
        }

        static func inserts(of body: Data) -> [String: [[String: Any]]] {
            rows("inserts", of: body)
        }

        static func rows(_ kind: String, of body: Data) -> [String: [[String: Any]]] {
            let change = try? JSONSerialization.jsonObject(with: body) as? [String: Any]
            return change?[kind] as? [String: [[String: Any]]] ?? [:]
        }

        private static func isLeftToTheServer(_ row: [String: Any], in table: String) -> Bool {
            table == "recipes" || (table == "foods" && !(row["emoji"] is String) && row["hasImage"] as? Bool != true)
        }

        private func chosen(for row: [String: Any], in table: String) -> [String: Any] {
            guard let pick, Self.isLeftToTheServer(row, in: table) else { return row }
            return row.merging(["emoji": pick]) { $1 }
        }
    }

    private let wait = Duration.milliseconds(400)
    private let clock = ContinuousClock()
    private let server = OSAllocatedUnfairLock(initialState: Server())
    private let userId = "6f9619ff-8b86-4011-b42d-00c04fc964ff"
    private let credential = AppleCredential(
        identityToken: "apple-identity-token",
        code: "apple-authorization-code",
        nonce: "the-raw-nonce-of-this-sign-in",
        user: "001234.apple-user",
        name: "Anna"
    )
    private let expectingEmoji = SyncReport(stop: .finished, expectsEmoji: true)
    private var schedulers: [SyncScheduler] = []

    private var uidOfUser: String {
        userId.uppercased()
    }

    private var sessionJSON: String {
        let token = "cal_\(userId.replacingOccurrences(of: "-", with: ""))_\(String(repeating: "k", count: 43))"
        return #"{"userId":"\#(userId)","token":"\#(token)","localCopy":"keep"}"#
    }

    override func tearDown() {
        schedulers.forEach { $0.stop() }
        schedulers = []
        super.tearDown()
    }

    private nonisolated static func body(of request: URLRequest) -> Data {
        if let body = request.httpBody { return body }
        guard let stream = request.httpBodyStream else { return Data() }
        stream.open()
        defer { stream.close() }
        var body = Data()
        var buffer = [UInt8](repeating: 0, count: 4096)
        while stream.hasBytesAvailable {
            let count = stream.read(&buffer, maxLength: buffer.count)
            guard count > 0 else { break }
            body.append(buffer, count: count)
        }
        return body
    }

    private func serve() {
        let server = server
        let session = sessionJSON
        URLProtocolStub.setHandler { request in
            guard let url = request.url else { throw URLError(.badURL) }
            let answer: (Int, Data)
            switch (request.httpMethod ?? "", url.path()) {
            case ("POST", "/v1/session"):
                answer = (200, Data(session.utf8))
            case ("GET", "/v1/data"):
                let known = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?
                    .first { $0.name == "knownRevision" }?.value.flatMap { Int($0) }
                answer = try server.withLock { try $0.download(known: known) }
            case ("POST", "/v1/changes"):
                let body = Self.body(of: request)
                answer = try server.withLock { try $0.apply(body) }
            default:
                throw URLError(.networkConnectionLost)
            }
            return (URLProtocolStub.makeResponse(statusCode: answer.0, url: url), answer.1)
        }
    }

    private func signedInData() async throws -> LocalData {
        let data = try await makeData(started: false)
        serve()
        let result = await AccountSession(data: data).signIn(with: credential)
        XCTAssertEqual(result, .signedIn(uid: uidOfUser), "The fixture: a sign-in the server accepted, so every run has its token.")
        return data
    }

    private func makeScheduler(on data: LocalData, wait: Duration? = nil) -> SyncScheduler {
        let scheduler = SyncScheduler(data: data, emojiWait: wait ?? self.wait)
        schedulers.append(scheduler)
        return scheduler
    }

    private func startedScheduler(wait: Duration? = nil) async throws -> (scheduler: SyncScheduler, data: LocalData) {
        let data = try await signedInData()
        let scheduler = makeScheduler(on: data, wait: wait)
        scheduler.start()
        try await waitForTheFirstDownload(of: data)
        return (scheduler, data)
    }

    private func waitForTheFirstDownload(of data: LocalData) async throws {
        let isDownloaded = await eventually { (try? data.store.readNow(.syncState()))?.epoch != nil }
        XCTAssertTrue(isDownloaded, "The fixture: a started scheduler begins with a download, and the copy is taken.")
        try await Task.sleep(for: .milliseconds(100))
        XCTAssertEqual(downloads(), 1, "The fixture: start() itself asks once at once.")
    }

    private func downloads() -> Int {
        URLProtocolStub.captured().count { $0.httpMethod == "GET" && $0.url?.path() == "/v1/data" }
    }

    private func sentChanges() -> Int {
        URLProtocolStub.captured().count { $0.httpMethod == "POST" && $0.url?.path() == "/v1/changes" }
    }

    private func momentOfDownload(number count: Int, within limit: Duration = .seconds(6)) async -> ContinuousClock.Instant? {
        let deadline = clock.now + limit
        while clock.now < deadline {
            if downloads() >= count { return clock.now }
            try? await Task.sleep(for: .milliseconds(10))
        }
        return nil
    }

    private func eventually(within limit: Duration = .seconds(6), _ isTrue: () async -> Bool) async -> Bool {
        let deadline = clock.now + limit
        while clock.now < deadline {
            if await isTrue() { return true }
            try? await Task.sleep(for: .milliseconds(10))
        }
        return false
    }

    private func assertNoMoreDownloads(
        than count: Int,
        after silence: Duration? = nil,
        _ message: String,
        file: StaticString = #filePath,
        line: UInt = #line
    ) async throws {
        try await Task.sleep(for: silence ?? wait * 3)
        XCTAssertEqual(downloads(), count, message, file: file, line: line)
    }

    func test_reportThatExpectsAnEmoji_asksTheServerOnceMore_afterTheWait_andNotBeforeIt() async throws {
        let (scheduler, _) = try await startedScheduler()
        let told = clock.now

        scheduler.receive(expectingEmoji)

        let asked = try await unwrapped(
            momentOfDownload(number: 2),
            "AC-3/AC-4: with the app open and online, a report that leaves an emoji to the server leads to one more GET /v1/data."
        )
        XCTAssertGreaterThanOrEqual(told.duration(to: asked), wait,
                                    "AC-3: the question is asked after the wait (about 8 s in the app), not before it: " +
                                        "the server writes its pick a few seconds after it accepted the change.")
        try await assertNoMoreDownloads(than: 2, "Decisions: one question only.")
        XCTAssertTrue(scheduler.isRunning, "Decisions: the restarted heartbeat is the scheduler's own, it keeps running.")
    }

    func test_defaultWait_isAboutEightSeconds() async throws {
        let data = try await signedInData()
        let scheduler = SyncScheduler(data: data)
        schedulers.append(scheduler)
        scheduler.start()
        try await waitForTheFirstDownload(of: data)
        let told = clock.now

        scheduler.receive(expectingEmoji)

        let asked = try await unwrapped(
            momentOfDownload(number: 2, within: .seconds(20)),
            "AC-3: the app asks once more by itself."
        )
        let waited = told.duration(to: asked)
        XCTAssertGreaterThanOrEqual(waited, .seconds(7), "AC-3: the pick appears about 8 s after the save, not earlier. Waited \(waited).")
    }

    func test_threeReportsInARow_askOnce_countedFromTheLast() async throws {
        let wait = Duration.milliseconds(700)
        let gap = Duration.milliseconds(150)
        let (scheduler, _) = try await startedScheduler(wait: wait)

        var last = clock.now
        for number in 0..<3 {
            if number > 0 { try await Task.sleep(for: gap) }
            try XCTSkipIf(last.duration(to: clock.now) > wait / 2, "This simulator is too slow to tell saves in a row from single ones.")
            last = clock.now
            scheduler.receive(expectingEmoji)
        }

        XCTAssertEqual(downloads(), 1, "AC-5: between saves that follow each other faster than the wait, nothing is asked.")
        let asked = try await unwrapped(momentOfDownload(number: 2), "AC-5: several saves in a row lead to a question.")
        XCTAssertGreaterThanOrEqual(last.duration(to: asked), wait,
                                    "AC-5: the question comes the whole wait after the LAST accepted save, not after the first.")
        try await assertNoMoreDownloads(than: 2, after: wait * 3, "AC-5: several saves in a row lead to ONE question to the server.")
    }

    func test_reportWithoutTheFlag_afterOneWithIt_neitherDropsNorDoublesTheQuestion() async throws {
        let (scheduler, _) = try await startedScheduler()

        scheduler.receive(expectingEmoji)
        scheduler.receive(SyncReport(stop: .finished))

        let asked = await momentOfDownload(number: 2)
        XCTAssertNotNil(asked, "AC-3: the recipe still gets its question when a save without an emoji (AC-7) follows it.")
        try await assertNoMoreDownloads(than: 2, "AC-7: the save that cannot get an emoji asks nothing more.")
    }

    func test_afterStop_noQuestionIsAsked() async throws {
        let (scheduler, _) = try await startedScheduler()
        scheduler.receive(expectingEmoji)

        scheduler.stop()

        try await assertNoMoreDownloads(than: 1, "AC-6: after sign-out (it stops the sync first) no question is asked.")
        XCTAssertFalse(scheduler.isRunning, "The fixture: the scheduler is stopped.")

        scheduler.receive(expectingEmoji)

        try await assertNoMoreDownloads(than: 1, "AC-6: a report that arrives after the sign-out starts no question either.")
        XCTAssertFalse(scheduler.isRunning, "AC-6: a late report does not start the sync again.")
    }

    func test_offline_noQuestionIsAsked_andTheReturnOfTheNetworkAsks() async throws {
        let (scheduler, _) = try await startedScheduler()

        scheduler.networkChanged(isOnline: false)
        scheduler.receive(expectingEmoji)

        try await assertNoMoreDownloads(than: 1, "AC-6: offline no question is asked.")

        scheduler.networkChanged(isOnline: true)

        let asked = await momentOfDownload(number: 2)
        XCTAssertNotNil(asked, "AC-6: the return of the network asks, as before.")
        try await assertNoMoreDownloads(than: 2, "AC-6: the return of the network asks once.")
    }

    func test_networkLostDuringTheWait_noQuestionIsAsked() async throws {
        let (scheduler, _) = try await startedScheduler()

        scheduler.receive(expectingEmoji)
        scheduler.networkChanged(isOnline: false)

        try await assertNoMoreDownloads(than: 1, "AC-6: offline no question is asked, also when the network left during the wait.")
    }

    func test_reportThatExpectsNoEmoji_asksNothingMore() async throws {
        let (scheduler, _) = try await startedScheduler()

        scheduler.receive(SyncReport(stop: .finished))
        scheduler.receive(SyncReport(stop: .unavailable))
        scheduler.receive(SyncReport(stop: .finished, expectsEmoji: false))

        try await assertNoMoreDownloads(than: 1, "AC-7: a save that cannot get an emoji from the server asks nothing more.")
    }

    func test_schedulerThatWasNeverStarted_asksNothing() async throws {
        let data = try await signedInData()
        let scheduler = makeScheduler(on: data)

        scheduler.receive(expectingEmoji)

        try await assertNoMoreDownloads(than: 0, "Only a RUNNING scheduler restarts its heartbeat; one that never started asks nothing.")
        XCTAssertFalse(scheduler.isRunning, "A report does not start the sync.")
        XCTAssertEqual(sentChanges(), 0)
    }

    func test_savedRecipe_showsTheServersPick_afterOneMoreQuestion_withoutLeavingTheScreen() async throws {
        server.withLock { $0.pick = "🍲" }
        let (scheduler, data) = try await startedScheduler()
        let stew = Dish.makeMock(
            id: nil,
            name: "Stew",
            emoji: nil,
            ingredients: [.makeMock(ingredientId: nil, name: "Beef", emoji: "🥩", source: .userCreated)]
        )
        try await DishRepository(data: data, images: MockRecipeImageRepository())
            .saveDishUpsertingIngredients(dish: stew, history: [], uid: uidOfUser)
        let before = await data.value(.recipes)
        XCTAssertEqual(before.map(\.emoji), [nil], "AC-1: the recipe has no emoji until the server's pick arrives.")
        let saved = clock.now

        let report = await scheduler.send()

        XCTAssertEqual(report?.stop, .finished, "The fixture: the server applied the change.")
        XCTAssertEqual(report?.expectsEmoji, true, "Decisions: the sync client says that the server will choose an emoji.")
        XCTAssertEqual(sentChanges(), 1, "CLAUDE.md: one action of the store is one queued change.")
        let body = try unwrapped(server.withLock { $0.changes.first }, "The server got the change.")
        let sent = Server.inserts(of: body)["recipes"]?.first
        XCTAssertEqual(sent?["name"] as? String, "Stew")
        XCTAssertTrue(sent?["emoji"] is NSNull, "Data: a new recipe row is sent with emoji null; the server fills it.")

        let asked = try await unwrapped(
            momentOfDownload(number: 2),
            "AC-3: the app asks the server once more by itself after a recipe was created."
        )
        XCTAssertGreaterThanOrEqual(saved.duration(to: asked), wait, "AC-3: the question comes after the wait, not right after the save.")
        let isShown = await eventually { await data.value(.recipes).map(\.emoji) == ["🍲"] }
        let recipes = await data.value(.recipes)
        XCTAssertTrue(isShown, "AC-3: the server's pick for a recipe just created appears without a restart. Got \(recipes.map(\.emoji)).")
        XCTAssertEqual(recipes.first?.ingredients.map(\.emoji), ["🥩"], "A product that has an emoji keeps it (AC-7).")
        try await assertNoMoreDownloads(than: 2, "Decisions: one question only; the answer to it asks for nothing more.")
        let unsent = await data.value(.unsentChanges)
        XCTAssertEqual(unsent, 0)
    }

    func test_recipeSavedFromAnEditorOpenedBeforeThePick_keepsThePick() async throws {
        server.withLock { $0.pick = "🍲" }
        let (scheduler, data) = try await startedScheduler()
        let dishes = DishRepository(data: data, images: MockRecipeImageRepository())
        let stew = Dish.makeMock(
            id: nil,
            name: "Stew",
            emoji: nil,
            ingredients: [.makeMock(ingredientId: nil, name: "Beef", emoji: "🥩", source: .userCreated)]
        )
        try await dishes.saveDishUpsertingIngredients(dish: stew, history: [], uid: uidOfUser)
        let opened = try await unwrapped(data.value(.recipes).first, "The fixture: the recipe is in the list.")
        XCTAssertNil(opened.emoji, "The fixture: the editor's copy is made before the pick, so it holds no emoji.")
        await scheduler.send()
        let isPicked = await eventually { await data.value(.recipes).map(\.emoji) == ["🍲"] }
        XCTAssertTrue(isPicked, "The fixture: the server's pick arrived while the editor was open.")
        XCTAssertEqual(downloads(), 2, "The fixture: the pick came with the one question after the save.")
        var edited = opened
        edited.name = "Better stew"

        try await dishes.saveDishUpsertingIngredients(dish: edited, history: [], uid: uidOfUser)

        let saved = await data.value(.recipes)
        XCTAssertEqual(saved.map(\.name), ["Better stew"], "The edit itself is saved, on the same recipe.")
        XCTAssertEqual(saved.map(\.emoji), ["🍲"],
                       "AC-8: a recipe opened for editing before the pick arrived and saved after it keeps the pick.")
        let report = await scheduler.send()
        XCTAssertEqual(report?.stop, .finished, "The fixture: the server applied the edit.")
        let body = try unwrapped(server.withLock { $0.changes.last }, "The server got the edit.")
        let update = Server.rows("updates", of: body)["recipes"]?.first
        XCTAssertEqual(update?["name"] as? String, "Better stew", "The fixture: the edit was sent as an update of the recipe.")
        XCTAssertNil(update?["emoji"], "Decisions: the stale editor never sends emoji null over the pick; the update has no emoji.")
        XCTAssertEqual(report?.expectsEmoji, true, "Decisions: every edit of a recipe in the app asks once more.")
        let asked = await momentOfDownload(number: 3)
        XCTAssertNotNil(asked, "Decisions: every edit of a recipe asks once more; the request answers 204.")
        try await assertNoMoreDownloads(than: 3, "Decisions: one question only.")
        let after = await data.value(.recipes)
        XCTAssertEqual(after.map(\.emoji), ["🍲"], "AC-8: the pick is still there after the question that followed the edit.")
        XCTAssertEqual(after.map(\.name), ["Better stew"])
    }

    func test_savedProductWithoutEmojiAndPicture_showsTheServersPick_afterOneMoreQuestion() async throws {
        server.withLock { $0.pick = "🍏" }
        let (scheduler, data) = try await startedScheduler()
        try await FoodRepository(data: data).saveCustomFood(.makeMock(name: "Apple", emoji: nil, imageURL: nil), uid: uidOfUser)
        let before = await data.value(.libraryFoods)
        XCTAssertEqual(before.map(\.emoji), [nil], "The fixture: the product has no emoji yet.")
        let saved = clock.now

        let report = await scheduler.send()

        XCTAssertEqual(report?.stop, .finished, "The fixture: the server applied the change.")
        XCTAssertEqual(report?.expectsEmoji, true, "Decisions: an inserted product without emoji and picture sets the report.")

        let asked = try await unwrapped(
            momentOfDownload(number: 2),
            "AC-4: the app asks once more by itself after a product was saved without an emoji and without a picture."
        )
        XCTAssertGreaterThanOrEqual(saved.duration(to: asked), wait, "AC-4: the question comes after the wait.")
        let isShown = await eventually { await data.value(.libraryFoods).map(\.emoji) == ["🍏"] }
        let library = await data.value(.libraryFoods)
        XCTAssertTrue(isShown, "AC-4: the server's pick for the product appears without a restart. Got \(library.map(\.emoji)).")
        try await assertNoMoreDownloads(than: 2, "Decisions: one question only.")
    }

    func test_savesThatCannotGetAnEmoji_askNothingMore() async throws {
        server.withLock { $0.pick = "🍏" }
        let (scheduler, data) = try await startedScheduler()
        let foods = FoodRepository(data: data)
        let apple = try await foods.saveCustomFood(.makeMock(name: "Apple", emoji: "🍎"), uid: uidOfUser)
        try await foods.commitCart(
            items: [.library(apple, grams: 100, logged: CachedMacros(kcal: 250, p: 10, f: 5, c: 40), day: "2026-12-20")],
            uid: uidOfUser
        )
        try await WeightRepository(data: data).upsert(uid: uidOfUser, day: CalendarDay(year: 2026, month: 12, day: 20), kg: 80)

        let report = await scheduler.send()

        XCTAssertEqual(report?.stop, .finished, "The fixture: the server applied the changes.")
        XCTAssertEqual(sentChanges(), 3, "The fixture: a product with an emoji, a diary entry and a weight were sent.")
        XCTAssertEqual(report?.expectsEmoji, false, "AC-7: none of these saves can get an emoji from the server.")
        try await assertNoMoreDownloads(
            than: 1,
            "AC-7: a diary entry, a weight and a product that has an emoji ask nothing more."
        )
        let library = await data.value(.libraryFoods)
        XCTAssertEqual(library.map(\.emoji), ["🍎"], "The product keeps the emoji it was saved with.")
    }

    func test_savedRecipe_afterStop_isNotSentAndAsksNothing() async throws {
        let (scheduler, data) = try await startedScheduler()
        try await DishRepository(data: data, images: MockRecipeImageRepository())
            .saveDishUpsertingIngredients(dish: .makeMock(id: nil, name: "Stew"), history: [], uid: uidOfUser)
        scheduler.stop()

        let report = await scheduler.send()

        XCTAssertNil(report, "AC-6: after sign-out the sync runs no more.")
        try await assertNoMoreDownloads(than: 1, "AC-6: after sign-out no question is asked.")
        XCTAssertEqual(sentChanges(), 0)
    }
}
