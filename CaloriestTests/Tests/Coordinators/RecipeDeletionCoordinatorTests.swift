import XCTest
@testable import Caloriest

@MainActor
final class RecipeDeletionCoordinatorTests: BaseTestCase {

    private func makeDish(id: String?, name: String = "Раф", imageURL: String? = nil) -> Dish {
        Dish.makeMock(id: id, name: name, imageURL: imageURL)
    }

    func test_twoDeletions_undoIsOfferedForTheLaterOne() {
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

    private let photoURL = "https://caloriest-api.comeodore.services/v1/recipe-image/N3xR7hQ_9mZpT2yLwKd5fA"

    func test_photoIsDeleted_onlyAfterTheServerAcceptedTheRecipeDelete() async {
        let repo = MockDishRepository()
        let imageRepo = MockRecipeImageRepository()
        let coordinator = RecipeDeletionCoordinator(imageRepository: imageRepo)

        coordinator.scheduleDeletion(
            of: makeDish(id: "dish-1", imageURL: photoURL), repo: repo, uid: "alice", window: .milliseconds(30)
        )
        await pollUntil(timeout: 10) { imageRepo.deleteCallCount == 1 }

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
        XCTAssertNil(coordinator.pending["dish-1"],
                     "Tapping Undo restores the row synchronously by clearing pending.")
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
        await pollUntil(timeout: 10) { repo.deleteDishCallCount == 1 }

        XCTAssertNil(coordinator.visibleToast)
        coordinator.undo(dishId: "dish-1")
        XCTAssertNotNil(coordinator.pending["dish-1"])
        await gate.open()
        await pollUntil(timeout: 10) { coordinator.pending.isEmpty }
    }

    func test_photoIsKept_whenAnotherRecipeShowsTheSameOne() async {
        let repo = MockDishRepository()
        repo.photoIdsInUse = ["N3xR7hQ_9mZpT2yLwKd5fA"]
        let imageRepo = MockRecipeImageRepository()
        let coordinator = RecipeDeletionCoordinator(imageRepository: imageRepo)

        coordinator.scheduleDeletion(
            of: makeDish(id: "dish-1", imageURL: photoURL), repo: repo, uid: "alice", window: .milliseconds(30)
        )
        await pollUntil(timeout: 10) { repo.photosAskedAbout == ["N3xR7hQ_9mZpT2yLwKd5fA"] }
        for _ in 0..<20 { await Task.yield() }

        XCTAssertEqual(repo.deleteDishCallCount, 1)
        XCTAssertEqual(imageRepo.deleteCallCount, 0)
    }
}
