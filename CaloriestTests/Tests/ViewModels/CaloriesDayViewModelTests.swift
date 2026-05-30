import CaloriestShared
import XCTest
@testable import Caloriest

@MainActor
final class CaloriesDayViewModelTests: BaseTestCase {

    private let testDay = CalendarDay(year: 2026, month: 5, day: 27)
    private let testUID = "test-uid-caloriesday"

    private typealias StreamPair = (
        stream: AsyncStream<DiaryEntriesSnapshot>,
        continuation: AsyncStream<DiaryEntriesSnapshot>.Continuation
    )

    private func makeStreamPair() -> StreamPair {
        var cap: AsyncStream<DiaryEntriesSnapshot>.Continuation!
        let stream = AsyncStream<DiaryEntriesSnapshot> { continuation in
            cap = continuation
        }
        return (stream, cap)
    }

    private func makeVM(stream: AsyncStream<DiaryEntriesSnapshot>) -> CaloriesDayViewModel {
        let s = stream
        return CaloriesDayViewModel { _, _ in s }
    }

    func test_start_initialPhaseIsLoading_beforeAnySnapshot_perRevealHeuristic() {
        let (stream, _) = makeStreamPair()
        let vm = makeVM(stream: stream)

        XCTAssertEqual(vm.phase, .loading,
                       "Reveal heuristic step 1: 'phase starts .loading' before start() is called. " +
                           "CLAUDE.md §7.1 + feature spec: skeleton loader remains visible until first authoritative snapshot.")
        XCTAssertTrue(vm.entries.isEmpty,
                      "Reveal heuristic step 1: entries starts empty before start() is called.")
    }

    func test_start_emptyFromCacheSnapshot_phaseStaysLoading_perRevealHeuristic() async {
        let (stream, continuation) = makeStreamPair()
        let vm = makeVM(stream: stream)

        let startTask = Task { await vm.start(uid: testUID, day: testDay) }
        defer { startTask.cancel() }

        await Task.yield()

        continuation.yield(DiaryEntriesSnapshot(entries: [], isFromCache: true))

        try? await Task.sleep(for: .milliseconds(50))

        XCTAssertEqual(vm.phase, .loading,
                       "Reveal heuristic step 3: 'An EMPTY-from-cache snapshot (isFromCache==true && entries.isEmpty) " +
                           "must KEEP .loading'. Feature spec: cache-empty snapshot is not authoritative — the server " +
                           "may still have data. The skeleton loader must remain visible.")
        XCTAssertTrue(vm.entries.isEmpty,
                      "Reveal heuristic step 4: entries updates on every snapshot — empty-from-cache yields [].")
    }

    func test_start_emptyFromCacheFollowedByServerSnapshotWithEntries_phaseBecomesLoaded_entriesPropagated_perRevealHeuristic() async {
        let entry = DiaryEntry.makeMock(day: "2026-05-27", meal: .breakfast)
        let (stream, continuation) = makeStreamPair()
        let vm = makeVM(stream: stream)

        let startTask = Task { await vm.start(uid: testUID, day: testDay) }
        defer { startTask.cancel() }

        await Task.yield()

        continuation.yield(DiaryEntriesSnapshot(entries: [], isFromCache: true))
        try? await Task.sleep(for: .milliseconds(30))
        XCTAssertEqual(vm.phase, .loading, "Pre-condition: still loading after empty-from-cache snapshot")

        continuation.yield(DiaryEntriesSnapshot(entries: [entry], isFromCache: false))

        await pollUntil(timeout: 1.0) { vm.phase == .loaded }

        XCTAssertEqual(vm.phase, .loaded,
                       "Reveal heuristic step 2: 'Flip to .loaded on the FIRST snapshot that is authoritative: " +
                           "!isFromCache'. Feature spec: server snapshot triggers reveal regardless of content.")
        XCTAssertEqual(vm.entries.count, 1,
                       "Reveal heuristic step 4: 'entries updates on every snapshot regardless of phase'. " +
                           "Server snapshot propagates [entry] to entries.")
        XCTAssertEqual(vm.entries.first?.meal, .breakfast,
                       "Reveal heuristic step 4: entries.first.meal equals the yielded entry's meal.")
    }

    func test_start_warmCacheNonEmptyFirstSnapshot_phaseBecomesLoadedImmediately_perRevealHeuristic() async {
        let entry = DiaryEntry.makeMock(day: "2026-05-27", meal: .lunch)
        let (stream, continuation) = makeStreamPair()
        let vm = makeVM(stream: stream)

        let startTask = Task { await vm.start(uid: testUID, day: testDay) }
        defer { startTask.cancel() }

        await Task.yield()

        continuation.yield(DiaryEntriesSnapshot(entries: [entry], isFromCache: true))

        await pollUntil(timeout: 1.0) { vm.phase == .loaded }

        XCTAssertEqual(vm.phase, .loaded,
                       "Reveal heuristic step 2: 'Flip to .loaded … !entries.isEmpty (warm cache already has data)'. " +
                           "Feature spec: a non-empty cache snapshot is authoritative — no need to wait for the server. " +
                           "The skeleton loader must disappear immediately.")
        XCTAssertEqual(vm.entries.count, 1,
                       "Reveal heuristic step 4: entries reflects the warm-cache snapshot.")
        XCTAssertEqual(vm.entries.first?.meal, .lunch,
                       "Reveal heuristic step 4: entries.first.meal matches the yielded warm-cache entry.")
    }

    func test_start_serverEmptySnapshot_phaseBecomesLoaded_perRevealHeuristic() async {
        let (stream, continuation) = makeStreamPair()
        let vm = makeVM(stream: stream)

        let startTask = Task { await vm.start(uid: testUID, day: testDay) }
        defer { startTask.cancel() }

        await Task.yield()

        continuation.yield(DiaryEntriesSnapshot(entries: [], isFromCache: false))

        await pollUntil(timeout: 1.0) { vm.phase == .loaded }

        XCTAssertEqual(vm.phase, .loaded,
                       "Reveal heuristic step 2: 'Flip to .loaded on the FIRST snapshot that is authoritative: !isFromCache'. " +
                           "Feature spec: server-confirmed snapshot is authoritative even when it carries zero entries — " +
                           "the user simply has no food logged yet for this day. Continuing to show the skeleton would be wrong.")
        XCTAssertTrue(vm.entries.isEmpty,
                      "Reveal heuristic step 4: entries reflects the server-confirmed empty snapshot.")
    }

    func test_start_entriesAlwaysReflectLatestSnapshot_perRevealHeuristic() async {
        let entryA = DiaryEntry.makeMock(day: "2026-05-27", meal: .breakfast)
        let entryB = DiaryEntry.makeMock(day: "2026-05-27", meal: .dinner)
        let (stream, continuation) = makeStreamPair()
        let vm = makeVM(stream: stream)

        let startTask = Task { await vm.start(uid: testUID, day: testDay) }
        defer { startTask.cancel() }

        await Task.yield()

        continuation.yield(DiaryEntriesSnapshot(entries: [entryA], isFromCache: false))
        await pollUntil(timeout: 1.0) { vm.phase == .loaded }
        XCTAssertEqual(vm.entries.count, 1, "Pre-condition: first snapshot landed with one entry")

        continuation.yield(DiaryEntriesSnapshot(entries: [entryA, entryB], isFromCache: false))
        await pollUntil(timeout: 1.0) { vm.entries.count == 2 }

        XCTAssertEqual(vm.entries.count, 2,
                       "Reveal heuristic step 4: 'entries updates on every snapshot regardless of phase'. " +
                           "Feature spec: each new snapshot (including post-reveal ones) replaces entries entirely, " +
                           "matching Firestore's listener model where the snapshot is the full current state.")
        let actualMeals = vm.entries.map(\.meal).sorted { $0.rawValue < $1.rawValue }
        let expectedMeals = [entryA.meal, entryB.meal].sorted { $0.rawValue < $1.rawValue }
        XCTAssertEqual(actualMeals, expectedMeals,
                       "Reveal heuristic step 4: entries contains both meals from the second snapshot.")
    }

    func test_start_phaseDoesNotDoubleFlip_onSubsequentServerSnapshots_perRevealHeuristic() async {
        let entryA = DiaryEntry.makeMock(day: "2026-05-27", meal: .breakfast)
        let entryB = DiaryEntry.makeMock(day: "2026-05-27", meal: .lunch)
        let (stream, continuation) = makeStreamPair()
        let vm = makeVM(stream: stream)

        let startTask = Task { await vm.start(uid: testUID, day: testDay) }
        defer { startTask.cancel() }

        await Task.yield()

        continuation.yield(DiaryEntriesSnapshot(entries: [entryA], isFromCache: false))
        await pollUntil(timeout: 1.0) { vm.phase == .loaded }
        XCTAssertEqual(vm.phase, .loaded, "Pre-condition: revealed after first server snapshot")

        continuation.yield(DiaryEntriesSnapshot(entries: [entryA, entryB], isFromCache: false))
        try? await Task.sleep(for: .milliseconds(50))

        XCTAssertEqual(vm.phase, .loaded,
                       "Reveal heuristic: once .loaded, phase does not regress to .loading on subsequent snapshots. " +
                           "Feature spec: 'Flip to .loaded on the FIRST authoritative snapshot' — the guard condition " +
                           "`if phase == .loading` in the implementation means the flip is one-directional.")
    }

    func test_start_safetyTimeout_phaseBecomesLoaded_afterTimeoutElapses_withNoAuthoritativeSnapshot() async {
        let (stream, continuation) = makeStreamPair()
        let vm = CaloriesDayViewModel(observe: { _, _ in stream }, safetyTimeout: .milliseconds(50))

        let startTask = Task { await vm.start(uid: testUID, day: testDay) }
        defer { startTask.cancel() }

        await Task.yield()

        continuation.yield(DiaryEntriesSnapshot(entries: [], isFromCache: true))

        XCTContext.runActivity(named: "Assert phase is .loading before safety timeout elapses") { _ in
            XCTAssertEqual(vm.phase, .loading,
                           "Phase must stay .loading before the 50 ms safety timeout: only empty-from-cache " +
                               "snapshots have arrived, which are non-authoritative per the reveal heuristic.")
        }

        await pollUntil(timeout: 1.0) { vm.phase == .loaded }

        XCTContext.runActivity(named: "Assert phase is .loaded after safety timeout elapses") { _ in
            XCTAssertEqual(vm.phase, .loaded,
                           "Safety-timeout spec: 'if no authoritative snapshot arrives (only empty-from-cache " +
                               "snapshots, or no snapshot at all), phase MUST flip from .loading to .loaded after " +
                               "safetyTimeout elapses'. Injected timeout = 50 ms. Source: CaloriesDayViewModel.init " +
                               "safetyTimeout parameter contract + feature spec in task description.")
        }
    }
}
