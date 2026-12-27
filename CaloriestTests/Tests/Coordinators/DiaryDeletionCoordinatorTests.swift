import XCTest
@testable import Caloriest

@MainActor
final class DiaryDeletionCoordinatorTests: BaseTestCase {

    private func makeEntry(id: String, meal: Meal = .breakfast) -> DiaryEntry {
        var entry = DiaryEntry.makeMock(meal: meal)
        entry.id = id
        return entry
    }

    private func afterItsTask(_ coordinator: DiaryDeletionCoordinator, act: () -> Void = {}) async {
        let task = coordinator.pending["diary-1"]?.task
        XCTAssertNotNil(task, "The fixture of this test: a scheduled deletion.")
        act()
        await task?.value
    }

    func test_undo_bringsTheEntryBack_andDeletesNothing() async {
        let repo = MockDiaryRepository()
        let coordinator = DiaryDeletionCoordinator()
        let entry = makeEntry(id: "diary-1")

        coordinator.scheduleDeletion(of: entry, foodName: "Greek yogurt", repo: repo, uid: "alice", window: .milliseconds(80))

        await afterItsTask(coordinator) {
            coordinator.undo(entryId: "diary-1")

            XCTAssertNil(coordinator.pending["diary-1"],
                         "Tapping Undo restores the row and rolls the macro ring back: undo removes the pending " +
                             "entry synchronously so the row reappears immediately.")
        }

        XCTAssertEqual(repo.deleteEntryCallCount, 0,
                       "Undo cancels via task.cancel(): the commit Task must not fire after undo and never reaches " +
                           "repo.deleteEntry.")
    }

    func test_entryIsDeleted_whenTheTimeToUndoIsOver() async {
        let repo = MockDiaryRepository()
        let coordinator = DiaryDeletionCoordinator()
        let entry = makeEntry(id: "diary-1")

        coordinator.scheduleDeletion(of: entry, foodName: "Greek yogurt", repo: repo, uid: "alice", window: .milliseconds(20))
        await afterItsTask(coordinator)

        XCTAssertEqual(repo.deleteEntryCallCount, 1,
                       "The undo window (4 s in the app) expires, the toast slides away and the deletion is " +
                           "committed: with no undo the coordinator calls repo.deleteEntry exactly once.")
        XCTAssertEqual(repo.deleteEntryLastArgs?.id, "diary-1",
                       "deleteEntry receives the original entryId.")
        XCTAssertEqual(repo.deleteEntryLastArgs?.uid, "alice",
                       "deleteEntry receives the uid passed to scheduleDeletion.")
        XCTAssertNil(coordinator.pending["diary-1"],
                     "After the commit, pending is cleaned up at the end of the Task body.")
    }

    func test_twoDeletions_undoIsOfferedForTheLaterOne() {
        let repo = MockDiaryRepository()
        let coordinator = DiaryDeletionCoordinator()

        coordinator.scheduleDeletion(of: makeEntry(id: "diary-1"), foodName: "first",
                                     repo: repo, uid: "alice", window: .seconds(60))
        coordinator.scheduleDeletion(of: makeEntry(id: "diary-2"), foodName: "second",
                                     repo: repo, uid: "alice", window: .seconds(60))

        XCTAssertEqual(coordinator.visibleToast?.foodName, "second",
                       "The toast shows the most recent deletion (a single toast at a time). The earlier one still " +
                           "commits when its timer fires; the user just doesn't see a second toast.")
        XCTAssertEqual(coordinator.pending.count, 2,
                       "Two pending deletions: the dict holds them both, each with its own task. Both diary-1 and " +
                           "diary-2 remain in pending; only the toast affords a single visible row.")
    }

    func test_afterTheWindow_undoIsNoLongerOffered_andTheRowStaysHiddenUntilTheDeleteIsApplied() async {
        let repo = MockDiaryRepository()
        let gate = AsyncGate()
        repo.deleteEntryHandler = { _, _ in await gate.wait() }
        let coordinator = DiaryDeletionCoordinator()

        coordinator.scheduleDeletion(
            of: makeEntry(id: "diary-1"), foodName: "Oats", repo: repo, uid: "alice", window: .milliseconds(20)
        )
        XCTAssertNotNil(coordinator.visibleToast)
        await pollUntil(timeout: 10) { repo.deleteEntryCallCount == 1 }

        XCTAssertNil(coordinator.visibleToast, "The delete is on its way, so Undo would do nothing")
        coordinator.undo(entryId: "diary-1")
        XCTAssertNotNil(coordinator.pending["diary-1"], "The row must not come back while it is being deleted")

        await gate.open()
        await pollUntil(timeout: 10) { coordinator.pending.isEmpty }
        XCTAssertEqual(repo.deleteEntryCallCount, 1)
    }

    func test_afterTheDelete_theRowStaysHidden_untilTheListHasHadTimeToDropIt() async throws {
        let repo = MockDiaryRepository()
        let gate = AsyncGate()
        repo.deleteEntryHandler = { _, _ in await gate.wait() }
        let coordinator = DiaryDeletionCoordinator()

        coordinator.scheduleDeletion(
            of: makeEntry(id: "diary-1"), foodName: "Oats", repo: repo, uid: "alice", window: .milliseconds(20)
        )
        let task = coordinator.pending["diary-1"]?.task
        await pollUntil(timeout: 10) { repo.deleteEntryCallCount == 1 }
        XCTAssertNotNil(coordinator.pending["diary-1"], "The fixture of this test: the delete is on its way and the row is hidden.")
        let returned = momentOfNextChange { coordinator.pending }
        let applied = ContinuousClock.now
        await gate.open()
        await task?.value

        XCTAssertTrue(coordinator.pending.isEmpty)
        let shownAgain = try XCTUnwrap(returned.withLock { $0 }, "The row leaves the list of the pending ones after its delete.")
        XCTAssertGreaterThanOrEqual(applied.duration(to: shownAgain), .milliseconds(100),
                                    "A deleted row stays hidden for 100 ms after its delete is applied, because the " +
                                        "list hears about it a moment later than the coordinator.")
    }

    func test_deletionIsDropped_whenTheCoordinatorIsGone() async {
        let repo = MockDiaryRepository()
        var coordinator: DiaryDeletionCoordinator? = DiaryDeletionCoordinator()
        coordinator?.scheduleDeletion(
            of: makeEntry(id: "diary-1"), foodName: "Oats", repo: repo, uid: "alice", window: .milliseconds(50)
        )
        let task = coordinator?.pending["diary-1"]?.task

        coordinator = nil
        await task?.value

        XCTAssertEqual(repo.deleteEntryCallCount, 0, "After a sign-out the old database must not be used any more")
    }
}
