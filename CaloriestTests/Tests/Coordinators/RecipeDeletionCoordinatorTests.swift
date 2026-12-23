import XCTest
@testable import Caloriest

@MainActor
final class RecipeDeletionCoordinatorTests: BaseTestCase {

    private func makeDish(id: String?, name: String = "Раф", imageURL: String? = nil) -> Dish {
        Dish.makeMock(id: id, name: name, imageURL: imageURL)
    }

    func test_scheduleDeletion_addsPendingKeyedByDishId_perSpec5_1UndoPattern() {
        let repo = MockDishRepository()
        let coordinator = RecipeDeletionCoordinator()

        coordinator.scheduleDeletion(of: makeDish(id: "dish-1"), repo: repo, uid: "alice", window: .seconds(60))

        XCTAssertNotNil(coordinator.pending["dish-1"],
                        "recipes.md §5.1: swipe Delete → confirm → 4 s undo toast — the pending dict keyed by dishId " +
                            "is what filters the row out of the visible list immediately.")
        XCTAssertEqual(coordinator.pending["dish-1"]?.dishName, "Раф",
                       "The toast label carries the dish name without an extra Firestore read.")
        XCTAssertEqual(repo.deleteDishCallCount, 0,
                       "caloriest-undo-delete pattern: nothing reaches Firestore until the window expires.")
    }

    func test_scheduleDeletion_missingDishId_isNoOp() {
        let repo = MockDishRepository()
        let coordinator = RecipeDeletionCoordinator()

        coordinator.scheduleDeletion(of: makeDish(id: nil), repo: repo, uid: "alice", window: .seconds(60))

        XCTAssertTrue(coordinator.pending.isEmpty,
                      "Without a dish id there is nothing to key or delete — the schedule is a logged no-op.")
    }

    func test_undo_withinWindow_cancelsCommit_deleteDishNeverCalled_perSpec5_1() async {
        let repo = MockDishRepository()
        let coordinator = RecipeDeletionCoordinator()
        coordinator.scheduleDeletion(of: makeDish(id: "dish-1"), repo: repo, uid: "alice", window: .milliseconds(80))

        coordinator.undo(dishId: "dish-1")

        XCTAssertNil(coordinator.pending["dish-1"],
                     "recipes.md §5.1: tapping Undo restores the row synchronously by clearing pending.")
        try? await Task.sleep(for: .milliseconds(300))
        XCTAssertEqual(repo.deleteDishCallCount, 0,
                       "caloriest-undo-delete pattern: undo cancels the scheduled task — the commit must never fire " +
                           "even after the original window has elapsed.")
    }

    func test_scheduleDeletion_windowExpires_callsDeleteDishOnce_withIdAndUid_perSpec5_1() async {
        let repo = MockDishRepository()
        let coordinator = RecipeDeletionCoordinator()

        coordinator.scheduleDeletion(of: makeDish(id: "dish-1"), repo: repo, uid: "alice", window: .milliseconds(50))
        try? await Task.sleep(for: .milliseconds(400))

        XCTAssertEqual(repo.deleteDishCallCount, 1,
                       "recipes.md §5.1: after the undo window expires the deletion commits exactly once.")
        XCTAssertEqual(repo.deleteDishLastArgs?.id, "dish-1",
                       "The commit deletes the scheduled dish doc.")
        XCTAssertEqual(repo.deleteDishLastArgs?.uid, "alice",
                       "The commit is scoped to the scheduling uid.")
        XCTAssertNil(coordinator.pending["dish-1"],
                     "Pending cleanup runs after the commit so the toast dismisses.")
    }

    func test_scheduleDeletion_sameDishTwice_supersedesEarlierPending() async throws {
        let repo = MockDishRepository()
        let coordinator = RecipeDeletionCoordinator()

        coordinator.scheduleDeletion(of: makeDish(id: "dish-1", name: "first"),
                                     repo: repo, uid: "alice", window: .milliseconds(60))
        let firstScheduledAt = try XCTUnwrap(coordinator.pending["dish-1"]?.scheduledAt)
        try await Task.sleep(for: .milliseconds(10))
        coordinator.scheduleDeletion(of: makeDish(id: "dish-1", name: "second"),
                                     repo: repo, uid: "alice", window: .milliseconds(60))

        let pending = try XCTUnwrap(coordinator.pending["dish-1"],
                                    "The second schedule replaces, not drops, the pending entry.")
        XCTAssertEqual(pending.dishName, "second",
                       "Re-scheduling the same dish cancels the first task and re-keys with the fresh snapshot.")
        XCTAssertGreaterThan(pending.scheduledAt, firstScheduledAt,
                             "The replacement is a new Pending, not an in-place mutation of the old one.")

        try await Task.sleep(for: .milliseconds(400))
        XCTAssertEqual(repo.deleteDishCallCount, 1,
                       "Only the superseding task commits — the cancelled first task must not double-delete.")
    }

    func test_visibleToast_returnsMostRecentPending_singleToastContract() {
        let repo = MockDishRepository()
        let coordinator = RecipeDeletionCoordinator()

        coordinator.scheduleDeletion(of: makeDish(id: "dish-1", name: "first"),
                                     repo: repo, uid: "alice", window: .seconds(60))
        coordinator.scheduleDeletion(of: makeDish(id: "dish-2", name: "second"),
                                     repo: repo, uid: "alice", window: .seconds(60))

        XCTAssertEqual(coordinator.visibleToast?.dishName, "second",
                       "Single visible toast at a time — the most recently scheduled deletion owns it; the earlier " +
                           "one still commits when its own timer fires.")
        XCTAssertEqual(coordinator.pending.count, 2,
                       "Both deletions stay pending with their own tasks.")
    }

    func test_undo_unknownDishId_isNoOp() {
        let repo = MockDishRepository()
        let coordinator = RecipeDeletionCoordinator()

        coordinator.undo(dishId: "not-pending")

        XCTAssertTrue(coordinator.pending.isEmpty,
                      "Undo on a non-pending id must not crash or mutate anything.")
        XCTAssertEqual(repo.deleteDishCallCount, 0,
                       "No repo side effects from a stray undo.")
    }

    private let photoURL = "https://caloriest-api.comeodore.services/v1/recipe-image/N3xR7hQ_9mZpT2yLwKd5fA"

    func test_photoIsDeleted_onlyAfterTheServerAcceptedTheRecipeDelete() async {
        let repo = MockDishRepository()
        let imageRepo = MockRecipeImageRepository()
        let coordinator = RecipeDeletionCoordinator(imageRepository: imageRepo)

        coordinator.scheduleDeletion(
            of: makeDish(id: "dish-1", imageURL: photoURL), repo: repo, uid: "alice", window: .milliseconds(30)
        )
        await pollUntil { imageRepo.deleteCallCount == 1 }

        XCTAssertEqual(repo.deleteDishCallCount, 1)
        XCTAssertEqual(imageRepo.deletedIds, ["N3xR7hQ_9mZpT2yLwKd5fA"])
    }

    func test_photoIsKept_whileTheServerHasNotAnswered() async {
        let repo = MockDishRepository()
        repo.acknowledgesDeletes = false
        let imageRepo = MockRecipeImageRepository()
        let coordinator = RecipeDeletionCoordinator(imageRepository: imageRepo)

        coordinator.scheduleDeletion(
            of: makeDish(id: "dish-1", imageURL: photoURL), repo: repo, uid: "alice", window: .milliseconds(30)
        )
        let task = coordinator.pending["dish-1"]?.task
        await task?.value

        XCTAssertEqual(repo.deleteDishCallCount, 1)
        XCTAssertNil(coordinator.pending["dish-1"], "The recipe is gone from the list at once")
        XCTAssertEqual(imageRepo.deleteCallCount, 0, "A refused delete brings the recipe back, and it needs its photo")
    }

    func test_undo_keepsTheRecipeAndItsPhoto() async {
        let repo = MockDishRepository()
        let imageRepo = MockRecipeImageRepository()
        let coordinator = RecipeDeletionCoordinator(imageRepository: imageRepo)

        coordinator.scheduleDeletion(
            of: makeDish(id: "dish-1", imageURL: photoURL), repo: repo, uid: "alice", window: .milliseconds(80)
        )
        let task = coordinator.pending["dish-1"]?.task
        coordinator.undo(dishId: "dish-1")
        await task?.value

        XCTAssertEqual(repo.deleteDishCallCount, 0)
        XCTAssertEqual(imageRepo.deleteCallCount, 0)
    }

    func test_missingOrForeignPhotoAddress_isNeverDeleted() async {
        for imageURL in [nil, "https://evil.example.com/v1/recipe-image/N3xR7hQ_9mZpT2yLwKd5fA"] {
            let repo = MockDishRepository()
            let imageRepo = MockRecipeImageRepository()
            let coordinator = RecipeDeletionCoordinator(imageRepository: imageRepo)

            coordinator.scheduleDeletion(
                of: makeDish(id: "dish-1", imageURL: imageURL), repo: repo, uid: "alice", window: .milliseconds(30)
            )
            let task = coordinator.pending["dish-1"]?.task
            await task?.value

            XCTAssertEqual(repo.deleteDishCallCount, 1)
            XCTAssertEqual(imageRepo.deleteCallCount, 0)
        }
    }

    func test_afterTheWindow_undoIsNoLongerOffered() async {
        let repo = MockDishRepository()
        let gate = AsyncGate()
        repo.deleteDishHandler = { _, _ in await gate.wait() }
        let coordinator = RecipeDeletionCoordinator()

        coordinator.scheduleDeletion(of: makeDish(id: "dish-1"), repo: repo, uid: "alice", window: .milliseconds(20))
        await pollUntil { repo.deleteDishCallCount == 1 }

        XCTAssertNil(coordinator.visibleToast)
        coordinator.undo(dishId: "dish-1")
        XCTAssertNotNil(coordinator.pending["dish-1"])
        await gate.open()
        await pollUntil { coordinator.pending.isEmpty }
    }

    func test_afterTheDelete_theRowStaysHidden_untilTheListHasHadTimeToDropIt() async {
        let repo = MockDishRepository()
        let coordinator = RecipeDeletionCoordinator()

        coordinator.scheduleDeletion(of: makeDish(id: "dish-1"), repo: repo, uid: "alice", window: .milliseconds(20))
        await pollUntil { repo.deleteDishCallCount == 1 }
        for _ in 0..<5 { await Task.yield() }

        XCTAssertNotNil(coordinator.pending["dish-1"], "The list hears about the delete a moment later than the coordinator")
        await pollUntil { coordinator.pending.isEmpty }
    }

    func test_photoIsKept_whenAnotherRecipeShowsTheSameOne() async {
        let repo = MockDishRepository()
        repo.photoIdsInUse = ["N3xR7hQ_9mZpT2yLwKd5fA"]
        let imageRepo = MockRecipeImageRepository()
        let coordinator = RecipeDeletionCoordinator(imageRepository: imageRepo)

        coordinator.scheduleDeletion(
            of: makeDish(id: "dish-1", imageURL: photoURL), repo: repo, uid: "alice", window: .milliseconds(30)
        )
        await pollUntil { repo.deleteDishCallCount == 1 }
        try? await Task.sleep(for: .milliseconds(100))

        XCTAssertEqual(imageRepo.deleteCallCount, 0)
    }
}
