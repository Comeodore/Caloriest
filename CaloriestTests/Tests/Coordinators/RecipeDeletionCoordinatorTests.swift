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

    func test_scheduleDeletion_repoThrowsOnce_retriesOnceAndCleansUp() async {
        let repo = MockDishRepository()
        var attempts = 0
        repo.deleteDishHandler = { _, _ in
            attempts += 1
            if attempts == 1 {
                throw NSError(domain: "firestore", code: -1)
            }
        }
        let coordinator = RecipeDeletionCoordinator()

        coordinator.scheduleDeletion(of: makeDish(id: "dish-1"), repo: repo, uid: "alice", window: .milliseconds(50))
        try? await Task.sleep(for: .milliseconds(400))

        XCTAssertEqual(repo.deleteDishCallCount, 2,
                       "RecipeDeletionCoordinator mirrors the diary coordinator's retry-once contract on a failed commit.")
        XCTAssertNil(coordinator.pending["dish-1"],
                     "Pending cleanup runs unconditionally — a leaked Pending would filter the row out forever.")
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

    // MARK: - Recipe-photo cleanup (recipe description + photo feature)

    func test_scheduleDeletion_windowExpires_dishHasValidPhoto_cleansUpExtractedId_expectedFromSpec() async {
        let repo = MockDishRepository()
        let imageRepo = MockRecipeImageRepository()
        let coordinator = RecipeDeletionCoordinator(imageRepository: imageRepo)
        let photoURL = "https://caloriest-api.comeodore.services/v1/recipe-image/N3xR7hQ_9mZpT2yLwKd5fA"

        coordinator.scheduleDeletion(
            of: makeDish(id: "dish-1", imageURL: photoURL), repo: repo, uid: "alice", window: .milliseconds(30)
        )
        await pollUntil { coordinator.imageCleanupTask != nil }
        await coordinator.imageCleanupTask?.value

        XCTAssertEqual(
            repo.deleteDishCallCount, 1,
            "Task spec: 'cleanup fires ONLY after the deferred Firestore delete commits' — by the time the image " +
                "cleanup task exists, the dish delete must already have committed."
        )
        XCTAssertEqual(
            imageRepo.deletedIds, ["N3xR7hQ_9mZpT2yLwKd5fA"],
            "The image repository must be called with the id extracted from dish.imageURL via RecipeImageURL.id(from:)."
        )
    }

    func test_scheduleDeletion_undoWithinWindow_imageCleanupNeverRuns_expectedFromSpec() async {
        let repo = MockDishRepository()
        let imageRepo = MockRecipeImageRepository()
        let coordinator = RecipeDeletionCoordinator(imageRepository: imageRepo)
        let photoURL = "https://caloriest-api.comeodore.services/v1/recipe-image/N3xR7hQ_9mZpT2yLwKd5fA"

        coordinator.scheduleDeletion(
            of: makeDish(id: "dish-1", imageURL: photoURL), repo: repo, uid: "alice", window: .milliseconds(80)
        )
        coordinator.undo(dishId: "dish-1")
        try? await Task.sleep(for: .milliseconds(300))

        XCTAssertEqual(repo.deleteDishCallCount, 0, "Undo must cancel the deferred Firestore delete.")
        XCTAssertNil(
            coordinator.imageCleanupTask,
            "Task spec: 'skipped on undo within the window' — with the Firestore delete cancelled, the image " +
                "cleanup must never even be scheduled."
        )
        XCTAssertEqual(imageRepo.deleteCallCount, 0, "The image repository must never be called after an undo.")
    }

    func test_scheduleDeletion_dishHasNoImageURL_cleanupSkipped_expectedFromSpec() async {
        let repo = MockDishRepository()
        let imageRepo = MockRecipeImageRepository()
        let coordinator = RecipeDeletionCoordinator(imageRepository: imageRepo)

        coordinator.scheduleDeletion(
            of: makeDish(id: "dish-1", imageURL: nil), repo: repo, uid: "alice", window: .milliseconds(30)
        )
        try? await Task.sleep(for: .milliseconds(300))

        XCTAssertEqual(repo.deleteDishCallCount, 1, "Precondition: the dish delete itself still commits.")
        XCTAssertNil(
            coordinator.imageCleanupTask,
            "Task spec: 'skipped when dish.imageURL nil' — a recipe with no photo must never schedule an image cleanup."
        )
        XCTAssertEqual(imageRepo.deleteCallCount, 0, "The image repository must never be called for a photo-less recipe.")
    }

    func test_scheduleDeletion_dishHasForeignImageURL_cleanupSkipped_securitySpec() async {
        let repo = MockDishRepository()
        let imageRepo = MockRecipeImageRepository()
        let coordinator = RecipeDeletionCoordinator(imageRepository: imageRepo)
        let foreignURL = "https://evil.example.com/v1/recipe-image/N3xR7hQ_9mZpT2yLwKd5fA"

        coordinator.scheduleDeletion(
            of: makeDish(id: "dish-1", imageURL: foreignURL), repo: repo, uid: "alice", window: .milliseconds(30)
        )
        try? await Task.sleep(for: .milliseconds(300))

        XCTAssertEqual(repo.deleteDishCallCount, 1, "Precondition: the dish delete itself still commits.")
        XCTAssertNil(
            coordinator.imageCleanupTask,
            "Task spec: 'skipped when dish.imageURL ... foreign' — RecipeImageURL.id(from:) returns nil for a " +
                "foreign-host URL, so scheduleImageCleanup must bail out before ever calling the image repository."
        )
        XCTAssertEqual(imageRepo.deleteCallCount, 0, "A foreign imageURL must never reach the image repository.")
    }

    func test_scheduleDeletion_dishDeleteFailsBothAttempts_imageCleanupNeverScheduled_expectedFromSpec() async {
        let repo = MockDishRepository()
        repo.deleteDishHandler = { _, _ in throw NSError(domain: "firestore", code: -1) }
        let imageRepo = MockRecipeImageRepository()
        let coordinator = RecipeDeletionCoordinator(imageRepository: imageRepo)
        let photoURL = "https://caloriest-api.comeodore.services/v1/recipe-image/N3xR7hQ_9mZpT2yLwKd5fA"

        coordinator.scheduleDeletion(
            of: makeDish(id: "dish-1", imageURL: photoURL), repo: repo, uid: "alice", window: .milliseconds(30)
        )
        try? await Task.sleep(for: .milliseconds(400))

        XCTAssertEqual(repo.deleteDishCallCount, 2, "Precondition: both the initial attempt and the one retry failed.")
        XCTAssertNil(
            coordinator.imageCleanupTask,
            "Task spec: 'cleanup fires ONLY after the deferred Firestore delete commits' — if the dish delete " +
                "never succeeds (even after the retry), the image cleanup must never be scheduled, or the photo " +
                "of a recipe that still exists in Firestore would be deleted."
        )
        XCTAssertEqual(imageRepo.deleteCallCount, 0, "No image cleanup call when the underlying delete never committed.")
    }
}
