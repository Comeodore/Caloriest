@testable import CaloriestStore
import GRDB
import XCTest

struct TestProof: IdentityProof {
    let appleSub: String
}

class ExtraServerTestCase: StoreTestCase {

    private struct Created: Decodable {
        let userId: UUID
    }

    private(set) var extra: RealServer!

    override func makeServer() throws -> any TestServer {
        extra = try .fromEnvironment("CALORIEST_EXTRA_SERVER")
        return extra
    }

    func call(_ path: String, _ body: some Encodable) async throws -> Data {
        let answer = try await extra.call("POST", path, body: JSONEncoder().encode(body))
        XCTAssertEqual(answer.status, 200, path)
        return answer.body
    }

    func link(_ source: UUID, to data: Dataset) async throws -> UUID {
        struct Body: Encodable {
            let source: String
            let data: [SyncedTable: [WireObject]]
        }
        return try await JSONDecoder().decode(Created.self, from: call("test/link", Body(source: source.wire, data: data.wire()))).userId
    }

    func signIn(as person: String) async throws -> (outcome: SignInOutcome, session: Session) {
        let answer = try await extra.transport.signIn(TestProof(appleSub: person), localUser: store.localUser(of: person))
        guard case let .signedIn(session) = answer else {
            XCTFail("\(answer)")
            throw CancellationError()
        }
        return try await (client.use(session, appleSub: person), session)
    }

    func assertRowsEqual(_ session: Session, file: StaticString = #filePath, line: UInt = #line) async throws {
        let phone = try await local().wire().sortedByKey()
        let remote = try await extra.copy(token: session.token)
        XCTAssertEqual(phone, remote.data, file: file, line: line)
    }
}

final class AccountTests: ExtraServerTestCase {

    private let person = UUID().uuidString

    override func setUp() async throws {
        try await super.setUp()
        try await store.eraseCopy()
    }

    func testUnsentChangesMoveToTheAccountThatTheOperatorLinked() async throws {
        let (_, temporary) = try await signIn(as: person)
        try await client.refresh()
        let target = DayTarget(kcal: 1111, macros: .zero)
        try await store.finishOnboarding(SyntheticData.profile, weightKg: 99, target: target, today: today)
        try await store.saveWeight(98, on: today.adding(days: 1))
        try await store.saveWeight(97, on: today.adding(days: 1))
        try await store.setManualTarget(target, today: today)
        try await log(addProduct("Unsent", barcode: "4820000000001"))

        var imported = SyntheticData(products: 8, recipes: 1, days: 12).dataset
        imported.profiles[0].displayName = "Imported"
        imported.foods[1].barcode = "04820000000001"
        let account = try await link(temporary.userId, to: imported)
        let refused = try await client.sendChanges()
        XCTAssertEqual(refused.stop, .signInNeeded, "the temporary account is gone, and nothing of the person was deleted")
        let waiting = try await unsent()

        let (outcome, session) = try await signIn(as: person)
        XCTAssertEqual(outcome, .ready)
        XCTAssertEqual(session.localCopy, .move)
        XCTAssertEqual(session.userId, account)
        try killAndReopen()
        try await client.use(session, appleSub: person)
        let gate = try await store.read(.launchGate())
        let kept = try await unsent()
        XCTAssertEqual(gate, .diary)
        XCTAssertEqual(kept, waiting)

        let report = try await client.refresh()
        XCTAssertEqual(report.stop, .finished)
        try await assertRowsEqual(session)
        let profile = try await store.read(.profile())
        let weights = try await store.read(.weights())
        let targets = try await local().dailyTargets
        let day = try await store.read(.day(today))
        XCTAssertEqual(profile, imported.profiles[0], "the profile of the account wins, without the manual target")
        XCTAssertEqual(targets, imported.sortedByKey().dailyTargets)
        XCTAssertEqual(weights.first { $0.day == today }?.kg, imported.weights.first { $0.day == today }?.kg)
        XCTAssertEqual(weights.last?.kg, 97, "a day the account has not, and its second change")
        XCTAssertEqual(day.last?.name, "Unsent")
        let unsentProduct = try await store.read(.product(XCTUnwrap(day.last?.entry.foodId)))
        XCTAssertEqual(unsentProduct?.inLibrary, false, "the account has a product with this barcode")
        XCTAssertEqual(day.count, imported.diaryEntries.filter { $0.day == today }.count + 1)
        let state = try await state()
        XCTAssertEqual(state?.isMoving, false)
    }

    func testAMovedQueueDoesNotLeadToTheOnboardingBeforeTheAccountIsDownloaded() async throws {
        let (_, temporary) = try await signIn(as: person)
        try await client.refresh()
        let before = try await store.read(.launchGate())
        XCTAssertEqual(before, .needsOnboarding)
        _ = try await addProduct("Unsent")
        _ = try await link(temporary.userId, to: SyntheticData(products: 8, recipes: 1, days: 12).dataset)
        _ = try await signIn(as: person)
        let moved = try await store.read(.launchGate())
        XCTAssertEqual(moved, .notDownloadedYet)
        try await client.refresh()
        let after = try await store.read(.launchGate())
        XCTAssertEqual(after, .diary)
    }

    func testAnAccountWithoutAProfileTakesTheOneOfTheQueue() async throws {
        let (_, temporary) = try await signIn(as: person)
        try await client.refresh()
        try await store.finishOnboarding(SyntheticData.profile, weightKg: 99, target: DayTarget(kcal: 1111, macros: .zero), today: today)
        var imported = Dataset()
        imported.weights = [Weight(day: today, kg: 70)]
        _ = try await link(temporary.userId, to: imported)
        let (_, session) = try await signIn(as: person)
        let report = try await client.refresh()
        XCTAssertEqual(report.stop, .finished)
        let profile = try await store.read(.profile())
        let weight = try await store.read(.latestWeight())
        let target = try await store.read(.target(on: today))
        XCTAssertEqual(profile, SyntheticData.profile)
        XCTAssertEqual(weight?.kg, 70)
        XCTAssertEqual(target?.kcal, 1111)
        try await assertRowsEqual(session)
    }

    func testADeletedAccountIsErasedOnlyWithoutUnsentChanges() async throws {
        let (_, first) = try await signIn(as: person)
        try await log(addProduct("Sent"))
        try await client.refresh()
        _ = try await addProduct("Unsent")
        let deletion = await extra.transport.deleteAccount(token: first.token)
        XCTAssertEqual(deletion, .deleted)
        let before = try await local()

        let (asked, second) = try await signIn(as: person)
        XCTAssertEqual(second.localCopy, .erase)
        XCTAssertEqual(asked, .unsentChangesOfAnotherAccount)
        let kept = try await local()
        let stopped = try await client.refresh()
        XCTAssertEqual(kept, before)
        XCTAssertEqual(stopped.stop, .signInNeeded)

        try await store.eraseCopy()
        let (outcome, session) = try await signIn(as: person)
        XCTAssertEqual(outcome, .ready)
        let report = try await client.refresh()
        XCTAssertEqual(report.stop, .finished)
        try await assertRowsEqual(session)
    }

    func testACopyTheServerCannotExplainIsKeptWithoutASession() async throws {
        _ = try await store.use(Session(userId: UUID(), token: "t"), appleSub: person)
        _ = try await addProduct("The only copy")
        let before = try await local()
        let (outcome, session) = try await signIn(as: person)
        XCTAssertEqual(session.localCopy, .keep)
        XCTAssertEqual(outcome, .copyIsKept)
        let report = try await client.refresh()
        let after = try await local()
        XCTAssertEqual(report.stop, .signInNeeded)
        XCTAssertEqual(before, after)
    }

    func testAReplacedTrialCopyIsErasedAndTheNewOneComesWithTheNextSignIn() async throws {
        let (_, first) = try await signIn(as: person)
        _ = try await link(first.userId, to: SyntheticData(products: 8, recipes: 1, days: 12).dataset)
        let (_, trial) = try await signIn(as: person)
        try await client.refresh()
        try await log(addProduct("Tried out"))
        try await client.sendChanges()
        _ = try await addProduct("Never sent")

        let fresh = SyntheticData(products: 12, recipes: 2, days: 20).dataset
        let replacement = try await replaceCopy(of: trial, with: fresh)
        let report = try await client.sendChanges()
        XCTAssertEqual(report, SyncReport(stop: .accountDeleted, undone: []))
        let left = try await local()
        let unsent = try await unsent()
        let gate = try await store.read(.launchGate())
        let known = try await store.localUser(of: person)
        XCTAssertEqual(left, Dataset())
        XCTAssertEqual(unsent, 0)
        XCTAssertEqual(gate, .notDownloadedYet)
        XCTAssertNil(known)
        let stopped = try await client.refresh()
        XCTAssertEqual(stopped.stop, .signInNeeded)

        try killAndReopen()
        let (outcome, session) = try await signIn(as: person)
        XCTAssertEqual(outcome, .ready)
        XCTAssertEqual(session.userId, replacement)
        let downloaded = try await client.refresh()
        XCTAssertEqual(downloaded, SyncReport(stop: .finished, undone: []))
        let rows = try await local()
        XCTAssertEqual(rows, fresh.sortedByKey())
        try await assertRowsEqual(session)
    }

    private func replaceCopy(of trial: Session, with rows: Dataset) async throws -> UUID {
        let deletion = await extra.transport.deleteAccount(token: trial.token)
        XCTAssertEqual(deletion, .deleted)
        guard case let .signedIn(empty) = await extra.transport.signIn(TestProof(appleSub: person), localUser: nil) else {
            throw CancellationError()
        }
        return try await link(empty.userId, to: rows)
    }

    func testARecipeKeepsAPhotoThatIsReallyOnTheServer() async throws {
        struct Uploaded: Decodable {
            let id: String
            let url: String?
        }
        let (_, session) = try await signIn(as: person)
        let jpeg = Data([0xFF, 0xD8, 0xFF, 0xE0] + Array(repeating: 1, count: 100))
        let upload = try await extra.call("POST", "v1/recipe-image", token: session.token, body: jpeg)
        guard upload.status != 404 else { throw XCTSkip("the reference server has no photos") }
        let photo = try JSONDecoder().decode(Uploaded.self, from: upload.body)
        XCTAssertEqual(photo.url?.hasSuffix("/v1/recipe-image/\(photo.id)"), true)

        let bread = try await addProduct("Bread")
        let id = try await store.saveRecipe(RecipeDraft(name: "Toast", photoId: photo.id, ingredients: [.init(item: .product(bread), grams: 50)]))
        let report = try await client.refresh()
        XCTAssertEqual(report, SyncReport(stop: .finished, undone: [], expectsEmoji: true))
        XCTAssertEqual(network.refusals, [])
        let recipe = try await store.read(.recipe(id))
        XCTAssertEqual(recipe?.recipe.photoId, photo.id)
        try await assertRowsEqual(session)
        let inUse = try await extra.call("DELETE", "v1/recipe-image/\(photo.id)", token: session.token)
        XCTAssertEqual(inUse.status, 409, "a recipe shows it")

        try await store.removeRecipe(id)
        try await client.sendChanges()
        let deleted = try await extra.call("DELETE", "v1/recipe-image/\(photo.id)", token: session.token)
        XCTAssertEqual(deleted.status, 200)
        XCTAssertEqual(try JSONDecoder().decode([String: Bool].self, from: deleted.body), ["deleted": true])
        let shown = try await extra.call("GET", "v1/recipe-image/\(photo.id)")
        XCTAssertEqual(shown.status, 404)
    }

    func testDeletingTheAccountAsksAppleOnceAndErasesTheCopy() async throws {
        let (_, session) = try await signIn(as: person)
        try await log(addProduct("Milk"))
        try await client.refresh()
        let stranger = await deletion(provingWith: [nil])
        XCTAssertEqual(stranger, .deleted, "signed in a moment ago: Apple is not asked")
        let left = try await local()
        XCTAssertEqual(left, Dataset())
        let repeated = await extra.transport.deleteAccount(token: session.token)
        XCTAssertEqual(repeated, .deleted, "410 on a repeat is done")
    }

    func testAnOldSignInIsConfirmedBeforeTheAccountIsDeleted() async throws {
        let (_, session) = try await signIn(as: person)
        try await log(addProduct("Milk"))
        try await client.refresh()
        _ = try await call("test/old-sign-in", ["userId": session.userId.wire])
        let before = try await local()

        let cancelled = await deletion(provingWith: [nil])
        let another = await deletion(provingWith: [UUID().uuidString])
        let report = try await client.refresh()
        let kept = try await local()
        XCTAssertEqual([cancelled, another], [.cancelled, .anotherPerson])
        XCTAssertEqual(report.stop, .finished, "reauth_required does not end the session")
        XCTAssertEqual(before, kept)

        let deleted = await deletion(provingWith: [person])
        let left = try await local()
        XCTAssertEqual(deleted, .deleted)
        XCTAssertEqual(left, Dataset())
        let gate = try await store.read(.launchGate())
        XCTAssertEqual(gate, .notDownloadedYet)
    }

    func testDeletingWithAnEndedSessionAsksToSignIn() async throws {
        let (_, session) = try await signIn(as: person)
        _ = try await addProduct("Milk")
        let isOut = await extra.transport.signOut(token: session.token)
        let isOutAgain = await extra.transport.signOut(token: "nonsense")
        XCTAssertEqual([isOut, isOutAgain], [true, true])
        let answer = await deletion(provingWith: [person])
        XCTAssertEqual(answer, .signInNeeded)
        let unsent = try await unsent()
        XCTAssertEqual(unsent, 1)
    }

    func testEveryAnswerAboutTheAccountIsRead() {
        let bodies: (String) -> Data = { Data(#"{"code": "\#($0)"}"#.utf8) }
        XCTAssertEqual(AccountAnswer.signIn(status: 401, body: bodies("apple_refused")), .appleRefused)
        XCTAssertEqual(AccountAnswer.signIn(status: 503, body: bodies("apple_unavailable")), .unavailable)
        XCTAssertEqual(AccountAnswer.signIn(status: 503, body: bodies("unavailable")), .unavailable)
        XCTAssertEqual(AccountAnswer.signIn(status: 200, body: Data("<html>".utf8)), .unavailable)
        XCTAssertEqual(
            AccountAnswer.signIn(status: 422, body: Data(#"{"code": "refused", "reason": "localUser"}"#.utf8)), .refused(reason: "localUser")
        )
        XCTAssertEqual(AccountAnswer.confirm(status: 200, body: Data("{}".utf8)), .confirmed)
        XCTAssertEqual(AccountAnswer.confirm(status: 409, body: bodies("different_apple_account")), .anotherPerson)
        XCTAssertEqual(AccountAnswer.confirm(status: 401, body: bodies("apple_refused")), .appleRefused)
        XCTAssertEqual(AccountAnswer.confirm(status: 401, body: bodies("session_ended")), .sessionEnded)
        XCTAssertEqual(AccountAnswer.confirm(status: 410, body: bodies("account_deleted")), .accountDeleted)
        XCTAssertEqual(AccountAnswer.confirm(status: 503, body: bodies("apple_unavailable")), .unavailable)
        XCTAssertEqual(AccountAnswer.deletion(status: 401, body: bodies("reauth_required")), .confirmFirst)
        XCTAssertEqual(AccountAnswer.deletion(status: 401, body: bodies("session_ended")), .sessionEnded)
        XCTAssertEqual(AccountAnswer.deletion(status: 503, body: bodies("deletion_incomplete")), .unavailable)
        XCTAssertEqual(AccountAnswer.deletion(status: 410, body: bodies("account_deleted")), .deleted)
        XCTAssertEqual(AccountAnswer.deletion(status: 500, body: Data()), .unavailable)
    }

    func testTheProofOfAppleHasTheNamesOfTheProtocol() throws {
        let body = try JSONEncoder().encode(AppleProof(identityToken: "a", code: "b", nonce: "c"))
        XCTAssertEqual(try JSONDecoder().decode([String: String].self, from: body), ["identityToken": "a", "code": "b", "nonce": "c"])
    }

    private func deletion(provingWith people: [String?]) async -> AccountDeletion? {
        let left = Counter()
        return try? await client.deleteAccount(over: extra.transport) {
            defer { left.increment() }
            guard people.indices.contains(left.value), let person = people[left.value] else { return nil }
            return TestProof(appleSub: person)
        }
    }
}

final class VersionTests: ExtraServerTestCase {

    func testAnAppThatIsTooOldKeepsEverythingAndStops() async throws {
        try await signIn()
        _ = try await addProduct("Waiting")
        let before = try await local()
        let url = extra.url
        let old = FaultyTransport(HTTPTransport(server: url, contract: 1))
        let client = try SyncClient(store: XCTUnwrap(store), transport: old, token: account.token)
        for _ in 0..<2 {
            let report = try await client.refresh()
            XCTAssertEqual(report, SyncReport(stop: .appTooOld(oldest: 2), undone: []))
        }
        XCTAssertEqual(old.requests.count, 1)
        let after = try await local()
        let unsent = try await unsent()
        XCTAssertEqual(before, after)
        XCTAssertEqual(unsent, 1)
        try killAndReopen()
        try await syncAndCompare()
    }

    func testAServerOlderThanTheAppIsAskedAgainLater() async throws {
        try await signIn()
        _ = try await addProduct("Waiting")
        let newer = try SyncClient(store: XCTUnwrap(store), transport: HTTPTransport(server: extra.url, contract: 9), token: account.token)
        let report = try await newer.refresh()
        XCTAssertEqual(report, SyncReport(stop: .unavailable, undone: []))
        try await syncAndCompare()
    }

    func testALockedAccountIsAskedAgainLater() async throws {
        try await signIn()
        _ = try await addProduct("Waiting")
        _ = try await call("test/lock", ["seconds": 1.2])
        let locked = try await client.sendChanges()
        XCTAssertEqual(locked, SyncReport(stop: .unavailable, undone: []))
        try await Task.sleep(for: .seconds(1.3))
        try await syncAndCompare()
        XCTAssertEqual(network.appliedCount, 1)
    }

    func testARefusedCopyKeepsEverythingAndIsOfferedAgainAtTheNextStart() async throws {
        try await signIn()
        let id = try await addProduct("Milk")
        try await client.sendChanges()
        let empty = RawCopy(epoch: account.epoch, revision: 0, data: [:])
        try await store.database.write { try $0.execute(sql: "UPDATE foods SET name = ' '") }
        _ = try await addProduct("Waiting")
        try await extra.restore(empty)
        let before = try await local()

        for _ in 0..<2 {
            let report = try await client.refresh()
            XCTAssertEqual(report, SyncReport(stop: .copyRefused(reason: "foods_name_check"), undone: []))
        }
        XCTAssertEqual(network.requests.filter { if case .giveBack = $0 { true } else { false } }.count, 1)
        let after = try await local()
        XCTAssertEqual(before, after)

        try await store.database.write { try $0.execute(sql: "UPDATE foods SET name = 'Milk' WHERE id = ?", arguments: [id]) }
        try killAndReopen()
        let report = try await client.refresh()
        XCTAssertEqual(report, SyncReport(stop: .finished, undone: [], expectsEmoji: true))
        try await assertPhoneEqualsServer()
    }

    func testChangesWithNamesTheServerDoesNotKnowAreRefusedNotRepeated() async throws {
        try await signIn()
        let answers = [
            #"{"id": "\#(UUID().wire)", "epoch": "\#(account.epoch)", "baseRevision": 0, "extra": {}}"#,
            #"{"id": "\#(UUID().wire)", "epoch": "\#(account.epoch)", "baseRevision": 0, "inserts": {"weights": [{"day": "2026-01-01", "kg": 1e999999}]}}"#
        ]
        for body in answers {
            let answer = await extra.answer(to: .change(Data(body.utf8)), token: account.token)
            guard case .refused = answer else { return XCTFail("\(answer)") }
        }
    }
}

struct ServerWithANewerPhone: TestServer {

    private struct Saved: Decodable {
        let saved: Bool
    }

    private struct NewerCopy: Decodable {
        let phone: [String: Set<WireObject>]
        let server: [String: Set<WireObject>]
    }

    let real: RealServer

    func answer(to request: SyncRequest, token: String) async -> SyncAnswer {
        await real.answer(to: request, token: token)
    }

    func reset() async throws -> TestAccount {
        try await real.reset()
    }

    func startNewEpoch() async throws -> TestAccount {
        try await real.startNewEpoch()
    }

    func write(_ change: Change) async throws -> Bool {
        let answer = try await real.call("POST", "test/newer-phone", body: JSONEncoder().encode(change))
        XCTAssertEqual(answer.status, 200)
        return try JSONDecoder().decode(Saved.self, from: answer.body).saved
    }

    func signOut(token: String) async throws {
        try await real.signOut(token: token)
    }

    func deleteAccount(token: String) async throws {
        try await real.deleteAccount(token: token)
    }

    func copy(token: String) async throws -> RawCopy {
        try await real.copy(token: token)
    }

    func restore(_ backup: RawCopy) async throws {
        try await real.restore(backup)
    }

    func newerRows() async throws -> [String: Set<WireObject>] {
        let answer = try await real.call("POST", "test/newer-copy")
        let copy = try JSONDecoder().decode(NewerCopy.self, from: answer.body)
        XCTAssertEqual(copy.phone, copy.server, "the newer phone and the server")
        return copy.server
    }
}

final class TwoVersionTests: StoreTestCase {

    private var newer: ServerWithANewerPhone!

    override func makeServer() throws -> any TestServer {
        newer = try ServerWithANewerPhone(real: .fromEnvironment("CALORIEST_NEWER_SERVER"))
        return newer
    }

    func testAnOlderAndANewerAppShareAnAccount() async throws {
        try await signIn()
        try await store.finishOnboarding(SyntheticData.profile, weightKg: 80, target: DayTarget(kcal: 2000, macros: .zero), today: today)
        let mine = try await addProduct("Mine")
        let soup = try await store.saveRecipe(RecipeDraft(name: "Soup", emoji: "🍲", ingredients: [.init(item: .product(mine), grams: 50)]))
        try await client.sendChanges()

        let theirs = product("Theirs").food(id: UUID(), inLibrary: true, createdAt: Instant(clock.next()))
        let brunch = DiaryEntry(
            id: UUID(), day: today, meal: .breakfast, foodId: theirs.id, recipeId: nil, grams: 10, kcal: 10,
            proteinG: nil, fatG: nil, carbsG: nil, createdAt: Instant(clock.next())
        )
        try await writeOnTheServer(
            inserts: [.foods: [theirs.wire()], .diaryEntries: [brunch.wire()], .profiles: [SyntheticData.profile.wire()]]
        )
        try await client.refresh()
        let food = try await store.read(.product(theirs.id))
        let entry = try await store.read(.day(today)).first?.entry
        XCTAssertEqual(food?.source, FoodSource(rawValue: "atb"), "a shop this app does not know")
        XCTAssertEqual(entry?.meal, .lunch, "brunch, as an older app gets it")

        try await store.renameProduct(theirs.id, name: "Renamed", brand: nil)
        var profile = SyntheticData.profile
        profile.heightCm = 181
        try await store.updatePlan(profile, clearsManualTarget: false, target: DayTarget(kcal: 2000, macros: .zero), today: today)
        try await log(theirs.id)
        var report = try await client.sendChanges()
        XCTAssertEqual(report, SyncReport(stop: .finished, undone: [], expectsEmoji: true))
        var rows = try await newer.newerRows()
        var stored = rows["foods"]?.first { $0["id"] == .text(theirs.id.wire) }
        XCTAssertEqual(stored?["name"], .text("Renamed"))
        XCTAssertEqual(stored?["source"], .text("atb"))
        XCTAssertEqual(stored?["fiberPer100"], .number(1.5), "an edit of the name leaves the newer field")
        XCTAssertEqual(rows["profiles"]?.first?["waterGoalMl"], .number(2750))
        XCTAssertEqual(rows["profiles"]?.first?["heightCm"], .number(181))
        XCTAssertNil(rows["recipes"]?.first?["emoji"])

        let edit = ProductEdit(name: "Renamed", brand: nil, isLiquid: false, per100: nutrition(200), servingG: nil)
        try await store.correctProduct(theirs.id, to: edit, updatesPastEntries: true)
        report = try await client.sendChanges()
        XCTAssertEqual(report, SyncReport(stop: .finished, undone: []))
        rows = try await newer.newerRows()
        stored = rows["foods"]?.first { $0["id"] == .text(theirs.id.wire) }
        XCTAssertEqual(stored?["fiberPer100"], .null, "new numbers take the old fiber with them")

        report = try await client.refresh()
        XCTAssertEqual(report, SyncReport(stop: .finished, undone: []))
        let recipe = try await store.read(.recipe(soup))
        XCTAssertNil(recipe?.recipe.emoji, "a field that is gone")
        XCTAssertEqual(network.refusals, [])
        try await assertPhoneEqualsServer()
    }

    func testARowThatANewerTableRefersToCanBeDeletedByAnOlderApp() async throws {
        try await signIn()
        let gone = try await addProduct("Gone")
        let kept = try await addProduct("Kept")
        try await client.sendChanges()
        try await makeFavorites(of: gone, kept)
        try await store.removeProduct(gone)
        let report = try await client.sendChanges()
        XCTAssertEqual(report, SyncReport(stop: .finished, undone: []))
        XCTAssertEqual(network.refusals, [])
        let favorites = try await favoriteProducts()
        XCTAssertEqual(favorites, [kept.wire])
        try await assertPhoneEqualsServer()
    }

    func testACopyGivenBackByAnOlderAppLeavesTheNewerTable() async throws {
        try await signIn()
        let gone = try await addProduct("Gone")
        let kept = try await addProduct("Kept")
        try await client.sendChanges()
        try await makeFavorites(of: gone, kept)
        try await client.refresh()
        let foods = try await server.copy(token: account.token).data[.foods] ?? []
        try await store.removeProduct(gone)
        try await client.sendChanges()

        _ = try await server.reset()
        var backup = Change()
        backup.inserts[.foods] = foods
        for change in [backup, Change()] {
            let isWritten = try await newer.real.write(change)
            XCTAssertTrue(isWritten)
        }
        try await makeFavorites(of: gone, kept)
        _ = try await server.startNewEpoch()

        let before = try await local()
        let report = try await client.refresh()
        XCTAssertEqual(report, SyncReport(stop: .finished, undone: []))
        XCTAssertEqual(network.requests.filter { if case .giveBack = $0 { true } else { false } }.count, 1)
        let after = try await local()
        let favorites = try await favoriteProducts()
        XCTAssertEqual(before, after)
        XCTAssertEqual(favorites, [kept.wire])
        try await assertPhoneEqualsServer()
    }

    private func makeFavorites(of products: UUID...) async throws {
        let rows = products.map { ["id": UUID().wire, "foodId": $0.wire, "note": "tasty"] }
        let answer = try await newer.real.call("POST", "test/newer-phone", body: JSONEncoder().encode(["inserts": ["favorites": rows]]))
        XCTAssertEqual(answer.status, 200)
    }

    private func favoriteProducts() async throws -> Set<String> {
        let rows = try await newer.newerRows()
        return Set((rows["favorites"] ?? []).compactMap { $0["foodId"]?.text })
    }
}
