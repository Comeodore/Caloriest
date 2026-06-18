import XCTest
@testable import Caloriest

@MainActor
final class DishRepositoryImportTests: BaseTestCase {

    private var repo: MockDishRepository {
        MockDishRepository()
    }

    func test_importDishes_noCollisionDistinctNames_writesAllDishes_expectedFromSpec() async throws {
        let mock = repo
        let incoming = [
            Dish.makeMock(id: "id-a", name: "Borscht"),
            Dish.makeMock(id: "id-b", name: "Varenyky"),
            Dish.makeMock(id: "id-c", name: "Holubtsi")
        ]

        let written = try await mock.importDishes(incoming, existing: [], uid: "uid1")

        XCTAssertEqual(written, 3,
                       "Spec: importDishes returns the count actually written (post-dedupe). " +
                           "3 distinct names against empty existing → 3 written. " +
                           "Catches: returning 0 (skips all), returning 1 (off-by-one), or returning incoming.count − 1.")
    }

    func test_importDishes_existingCollisionCaseInsensitive_skipsIncomingDish_expectedFromSpec() async throws {
        let mock = repo
        let existing = [Dish.makeMock(name: "borscht")]
        let incoming = [Dish.makeMock(id: "id-new", name: "Borscht")]

        let written = try await mock.importDishes(incoming, existing: existing, uid: "uid1")

        XCTAssertEqual(written, 0,
                       "Spec: dedupe is trimmed+lowercased name. Incoming 'Borscht'.lowercased() == " +
                           "existing 'borscht'.lowercased() → collision → skip. Returns 0. " +
                           "Catches: case-sensitive comparison that misses the collision (would return 1).")
    }

    func test_importDishes_existingCollisionLeadingTrailingWhitespace_skipsIncomingDish_expectedFromSpec() async throws {
        let mock = repo
        let existing = [Dish.makeMock(name: "pasta")]
        let incoming = [Dish.makeMock(id: "id-new", name: "Pasta ")]

        let written = try await mock.importDishes(incoming, existing: existing, uid: "uid1")

        XCTAssertEqual(written, 0,
                       "Spec: dedupe is trimmed+lowercased. 'Pasta '.trimmingCharacters(...).lowercased() == " +
                           "'pasta' matches existing 'pasta' → skip. Returns 0. " +
                           "Catches: missing trim step that would produce 'pasta ' != 'pasta' (returns 1, a bug).")
    }

    func test_importDishes_existingCollisionMixed_partialSkip_expectedFromSpec() async throws {
        let mock = repo
        let existing = [Dish.makeMock(name: "borscht ")]
        let incoming = [
            Dish.makeMock(id: "id-a", name: "Borscht"),
            Dish.makeMock(id: "id-b", name: "Varenyky")
        ]

        let written = try await mock.importDishes(incoming, existing: existing, uid: "uid1")

        XCTAssertEqual(written, 1,
                       "Spec: 'Borscht' normalizes to 'borscht' == existing 'borscht ' normalized → skip. " +
                           "'Varenyky' has no collision → written. Returns 1 (post-dedupe count). " +
                           "Catches: returning 2 (ignores collision) or 0 (skips everything).")
    }

    func test_importDishes_internalDuplicateFirstWins_returnsOne_expectedFromSpec() async throws {
        let mock = repo
        let incoming = [
            Dish.makeMock(id: "id-a", name: "Soup"),
            Dish.makeMock(id: "id-b", name: "SOUP")
        ]

        let written = try await mock.importDishes(incoming, existing: [], uid: "uid1")

        XCTAssertEqual(written, 1,
                       "Spec: collapse internal duplicates within incoming array (first wins). " +
                           "'Soup' and 'SOUP' both normalize to 'soup'; first is kept, second collapsed. " +
                           "Returns 1. Catches: returning 2 (treats them as distinct — missing lowercase fold).")
    }

    func test_importDishes_internalDuplicateWhitespaceDifferent_firstWins_returnsOne_expectedFromSpec() async throws {
        let mock = repo
        let incoming = [
            Dish.makeMock(id: "id-a", name: "Halushky"),
            Dish.makeMock(id: "id-b", name: " halushky ")
        ]

        let written = try await mock.importDishes(incoming, existing: [], uid: "uid1")

        XCTAssertEqual(written, 1,
                       "Spec: internal duplicate detection uses trimmed+lowercased. " +
                           "'Halushky' → 'halushky'; ' halushky ' trimmed+lowercased → 'halushky'. Collapse to 1. " +
                           "Catches: missing trim on internal dedup (returns 2, a bug).")
    }

    func test_importDishes_allCollideWithExisting_returnsZero_expectedFromSpec() async throws {
        let mock = repo
        let existing = [
            Dish.makeMock(name: "borscht"),
            Dish.makeMock(name: "varenyky")
        ]
        let incoming = [
            Dish.makeMock(id: "id-x", name: "Borscht"),
            Dish.makeMock(id: "id-y", name: "Varenyky")
        ]

        let written = try await mock.importDishes(incoming, existing: existing, uid: "uid1")

        XCTAssertEqual(written, 0,
                       "Spec: all incoming names match existing (case-insensitive) → all skipped. Returns 0. " +
                           "Catches: returning incoming.count (2) when every item should be skipped.")
    }

    func test_importDishes_emptyIncoming_returnsZero_expectedFromSpec() async throws {
        let mock = repo
        let existing = [Dish.makeMock(name: "soup")]

        let written = try await mock.importDishes([], existing: existing, uid: "uid1")

        XCTAssertEqual(written, 0,
                       "Spec: empty dishes array → nothing to write → returns 0. " +
                           "Catches: crash on empty input or a non-zero sentinel return (e.g. -1).")
    }

    func test_importDishes_emptyIncomingAndExisting_returnsZero_expectedFromSpec() async throws {
        let mock = repo

        let written = try await mock.importDishes([], existing: [], uid: "uid1")

        XCTAssertEqual(written, 0,
                       "Spec: no incoming, no existing → 0 written. " +
                           "Catches: any path that doesn't short-circuit on empty input.")
    }

    func test_importDishes_mixedCollisionsAndInternalDups_returnsPostDedupeCount_expectedFromSpec() async throws {
        let mock = repo
        let existing = [Dish.makeMock(name: "borscht")]
        let incoming = [
            Dish.makeMock(id: "id-a", name: "Varenyky"),
            Dish.makeMock(id: "id-b", name: "Borscht"),
            Dish.makeMock(id: "id-c", name: "Holubtsi"),
            Dish.makeMock(id: "id-d", name: "VARENYKY"),
            Dish.makeMock(id: "id-e", name: "Kapusniak")
        ]

        let written = try await mock.importDishes(incoming, existing: existing, uid: "uid1")

        XCTAssertEqual(written, 3,
                       "Spec: returned count == actually written (post-dedupe). " +
                           "Incoming 5: 'Borscht' collides with existing → skip (1 skipped). " +
                           "'VARENYKY' duplicates first 'Varenyky' internally → skip (2 skipped). " +
                           "Kept: Varenyky, Holubtsi, Kapusniak = 3 written. " +
                           "Catches: off-by-one combinations that return 2 or 4.")
    }

    func test_importDishes_chunkBoundary226Dishes_returnsCorrectCount_expectedFromSpec() async throws {
        let mock = repo
        let incoming = (0..<226).map { i in
            Dish.makeMock(id: "id-\(i)", name: "Dish \(i)")
        }

        let written = try await mock.importDishes(incoming, existing: [], uid: "uid1")

        XCTAssertEqual(written, 226,
                       "Spec: chunked ≤225 ops/batch. 226 distinct dishes → 2 batches (225 + 1). " +
                           "Total returned count must still be 226. " +
                           "Catches: an off-by-one in the chunk stride that loses the 226th item (returns 225), " +
                           "or a reset of the counter between batches (returns 1 or 0 after second batch).")
    }

    func test_importDishes_spyRecordsCallCount_expectedFromSpec() async throws {
        let mock = repo
        let incoming = [Dish.makeMock(id: "id-a", name: "Soup")]

        _ = try await mock.importDishes(incoming, existing: [], uid: "uid-spy")

        XCTAssertEqual(mock.importDishesCallCount, 1,
                       "Spec: the mock spy records every call so VM/flow tests can assert the repository " +
                           "was invoked exactly once per user action. " +
                           "Catches: a mock that doesn't increment the counter (spy is useless for VM tests).")
    }

    func test_importDishes_spyRecordsLastArgs_expectedFromSpec() async throws {
        let mock = repo
        let incoming = [Dish.makeMock(id: "id-a", name: "Borscht")]
        let existing = [Dish.makeMock(name: "existing")]

        _ = try await mock.importDishes(incoming, existing: existing, uid: "uid-spy")

        XCTAssertEqual(mock.importDishesLastDishes?.count, 1,
                       "Mock spy: lastDishes should record the incoming array as passed by the caller.")
        XCTAssertEqual(mock.importDishesLastDishes?.first?.name, "Borscht",
                       "Mock spy: incoming dish name is preserved in lastDishes — " +
                           "Catches: mock that stores a deduplicated copy rather than the raw input.")
        XCTAssertEqual(mock.importDishesLastExisting?.first?.name, "existing",
                       "Mock spy: lastExisting records the existing array as passed.")
        XCTAssertEqual(mock.importDishesLastUid, "uid-spy",
                       "Mock spy: uid is recorded so VM tests can assert the correct user scope was used.")
    }

    func test_importDishes_handlerOverride_usesHandlerReturn_expectedFromSpec() async throws {
        let mock = repo
        mock.importDishesHandler = { _, _, _ in 42 }
        let incoming = [Dish.makeMock(id: "id-a", name: "Soup")]

        let written = try await mock.importDishes(incoming, existing: [], uid: "uid1")

        XCTAssertEqual(written, 42,
                       "When a handler is set, the mock delegates to it so VM tests can inject " +
                           "arbitrary return values or thrown errors without touching the dedupe logic. " +
                           "Catches: mock that ignores the handler and always runs the in-memory dedupe.")
    }

    func test_importDishes_handlerThrows_propagatesError_expectedFromSpec() async throws {
        struct ImportError: Error {}
        let mock = repo
        mock.importDishesHandler = { _, _, _ in throw ImportError() }

        do {
            _ = try await mock.importDishes([Dish.makeMock(name: "Soup")], existing: [], uid: "uid1")
            XCTFail("Expected thrown ImportError to propagate from the handler.")
        } catch is ImportError {
        } catch {
            XCTFail("Wrong error type propagated: \(error)")
        }
    }
}
