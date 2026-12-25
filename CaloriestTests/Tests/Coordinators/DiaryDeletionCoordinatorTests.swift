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

    func test_scheduleDeletion_addsPendingEntry_perSkillContract() {
        let repo = MockDiaryRepository()
        let coordinator = DiaryDeletionCoordinator()
        let entry = makeEntry(id: "diary-1")

        coordinator.scheduleDeletion(of: entry, foodName: "Greek yogurt", repo: repo, uid: "alice", window: .seconds(60))

        XCTAssertNotNil(coordinator.pending["diary-1"],
                        "caloriest-undo-delete skill: 'Each pending deletion lives in a @MainActor-owned dict keyed by entry id'. " +
                            "scheduleDeletion must populate `pending[entryId]` synchronously so the View can filter the row out " +
                            "via `entries.filter { coordinator.pending[id] == nil }`.")
        XCTAssertEqual(coordinator.pending["diary-1"]?.foodName, "Greek yogurt",
                       "caloriest-undo-delete: 'foodName is passed in … toast has a label without an extra Firestore read'. " +
                           "Pending.foodName captures the resolved name at schedule time.")
    }

    func test_scheduleDeletion_missingEntryId_isNoOp_perSkillContract() {
        let repo = MockDiaryRepository()
        let coordinator = DiaryDeletionCoordinator()
        let entry = DiaryEntry.makeMock()

        coordinator.scheduleDeletion(of: entry, foodName: "x", repo: repo, uid: "alice", window: .seconds(60))

        XCTAssertTrue(coordinator.pending.isEmpty,
                      "caloriest-undo-delete: 'guard let entryId = entry.id else { return }' — without an id we can't " +
                          "key the dict or call repo.deleteEntry(id:) later. Spec source: DiaryDeletionCoordinator.scheduleDeletion " +
                          "guard at the top of the function; logs as .fault.")
    }

    func test_undo_removesPendingAndCancelsTask_perSkillContract() async {
        let repo = MockDiaryRepository()
        let coordinator = DiaryDeletionCoordinator()
        let entry = makeEntry(id: "diary-1")

        coordinator.scheduleDeletion(of: entry, foodName: "Greek yogurt", repo: repo, uid: "alice", window: .milliseconds(80))

        await afterItsTask(coordinator) {
            coordinator.undo(entryId: "diary-1")

            XCTAssertNil(coordinator.pending["diary-1"],
                         "caloriest-undo-delete: 'Tapping the Undo target → row is restored, macro ring rolls back'. " +
                             "undo removes the pending entry synchronously so the row reappears immediately. " +
                             "Spec source: DiaryDeletionCoordinator.undo(entryId:) `pending.removeValue(forKey:)`.")
        }

        XCTAssertEqual(repo.deleteEntryCallCount, 0,
                       "caloriest-undo-delete: 'Undo cancels via task.cancel()' — the commit Task must not fire after undo. " +
                           "Spec source: undo() calls `p.task.cancel()`, so the sleep inside the task throws " +
                           "CancellationError before reaching repo.deleteEntry.")
    }

    func test_scheduleDeletion_windowExpires_callsRepoDeleteEntry_perSkillContract() async {
        let repo = MockDiaryRepository()
        let coordinator = DiaryDeletionCoordinator()
        let entry = makeEntry(id: "diary-1")

        coordinator.scheduleDeletion(of: entry, foodName: "Greek yogurt", repo: repo, uid: "alice", window: .milliseconds(20))
        await afterItsTask(coordinator)

        XCTAssertEqual(repo.deleteEntryCallCount, 1,
                       "caloriest-undo-delete: '4-second timer expires → toast slides away, " +
                           "deletion is committed to Firestore'. After the window elapses with no undo, " +
                           "the coordinator calls repo.deleteEntry exactly once. Spec source: scheduleDeletion's " +
                           "Task body — `try await Task.sleep(for: window)` then `try await repo.deleteEntry(...)`.")
        XCTAssertEqual(repo.deleteEntryLastArgs?.id, "diary-1",
                       "caloriest-undo-delete: deleteEntry receives the original entryId.")
        XCTAssertEqual(repo.deleteEntryLastArgs?.uid, "alice",
                       "caloriest-undo-delete: deleteEntry receives the uid passed to scheduleDeletion.")
        XCTAssertNil(coordinator.pending["diary-1"],
                     "caloriest-undo-delete: after commit, pending is cleaned up. Spec source: " +
                         "`self.pending.removeValue(forKey: entryId)` at the end of the Task body.")
    }

    func test_scheduleDeletion_secondScheduleSameEntryId_cancelsFirst_perSkillContract() async throws {
        let repo = MockDiaryRepository()
        let coordinator = DiaryDeletionCoordinator()
        let entry = makeEntry(id: "diary-1")

        coordinator.scheduleDeletion(of: entry, foodName: "first", repo: repo, uid: "alice", window: .milliseconds(50))
        let first = try XCTUnwrap(coordinator.pending["diary-1"], "Pre-condition: first schedule populated pending")
        coordinator.scheduleDeletion(of: entry, foodName: "second", repo: repo, uid: "alice", window: .milliseconds(50))

        let secondPending = try XCTUnwrap(coordinator.pending["diary-1"],
                                          "Pending must exist after the second schedule call")
        XCTAssertEqual(secondPending.foodName, "second",
                       "caloriest-undo-delete: when scheduleDeletion is called twice for the same entryId, the second " +
                           "supersedes the first. Spec source: scheduleDeletion's leading `if let existing = pending[entryId] " +
                           "{ existing.task.cancel() }`.")
        XCTAssertNotEqual(secondPending.id, first.id,
                          "caloriest-undo-delete: the supersession replaces the Pending entirely, it does not change the old one.")
        XCTAssertTrue(first.task.isCancelled, "The deletion that was superseded is cancelled.")

        await first.task.value
        await secondPending.task.value

        XCTAssertEqual(repo.deleteEntryCallCount, 1,
                       "caloriest-undo-delete: only the second scheduled task commits; the first was cancelled before its sleep elapsed. " +
                           "Replacing a pending deletion does not fire deleteEntry twice.")
    }

    func test_visibleToast_returnsMostRecentPending_perSkillContract() {
        let repo = MockDiaryRepository()
        let coordinator = DiaryDeletionCoordinator()

        coordinator.scheduleDeletion(of: makeEntry(id: "diary-1"), foodName: "first",
                                     repo: repo, uid: "alice", window: .seconds(60))
        coordinator.scheduleDeletion(of: makeEntry(id: "diary-2"), foodName: "second",
                                     repo: repo, uid: "alice", window: .seconds(60))

        XCTAssertEqual(coordinator.visibleToast?.foodName, "second",
                       "caloriest-undo-delete: 'Visible toast shows the most recent (single toast at a time). " +
                           "The earlier one still commits when its timer fires; user just doesn't see a second toast.' " +
                           "Spec source: visibleToast computed property using `pending.values.max { $0.scheduledAt < $1.scheduledAt }`.")
        XCTAssertEqual(coordinator.pending.count, 2,
                       "caloriest-undo-delete: 'Two pending deletions: dict holds them both, each with its own task.' " +
                           "Both diary-1 and diary-2 remain in pending; only the toast affords a single visible row.")
    }

    func test_undo_unknownEntryId_isNoOp_perSkillContract() {
        let repo = MockDiaryRepository()
        let coordinator = DiaryDeletionCoordinator()

        coordinator.undo(entryId: "not-pending")

        XCTAssertTrue(coordinator.pending.isEmpty,
                      "caloriest-undo-delete: 'guard let p = pending.removeValue(forKey: entryId) else { return }' — " +
                          "undo on a non-pending id is a no-op. Spec source: DiaryDeletionCoordinator.undo(entryId:) guard.")
        XCTAssertEqual(repo.deleteEntryCallCount, 0,
                       "undo on a non-pending id does not cause any repo side effects.")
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
                                    "CLAUDE.md: a deleted row stays hidden for 100 ms after its delete is applied, because the " +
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
