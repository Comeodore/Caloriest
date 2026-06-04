import CaloriestShared
import XCTest
@testable import Caloriest

@MainActor
final class CaloriesDayViewModelTests: BaseTestCase {

    private let testDay = CalendarDay(year: 2026, month: 5, day: 27)
    private let dayB = CalendarDay(year: 2026, month: 5, day: 28)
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

    func test_start_firstEmptyFromCacheSnapshot_revealsEmpty_phaseBecomesLoaded_perOfflineFirstFirstReveal() async {
        let (stream, continuation) = makeStreamPair()
        let vm = makeVM(stream: stream)

        let startTask = Task { await vm.start(uid: testUID, day: testDay) }
        defer { startTask.cancel() }

        await Task.yield()

        continuation.yield(DiaryEntriesSnapshot(entries: [], isFromCache: true))

        await pollUntil(timeout: 1.0) { vm.phase == .loaded }

        XCTAssertEqual(vm.phase, .loaded,
                       "New spec (offline-first first reveal): the FIRST snapshot for a freshly-started day is " +
                           "REVEALED even when it is empty-from-cache. The cache is authoritative for the first reveal — " +
                           "a freshly-started empty day must not wait for the server roundtrip or the safety timeout. " +
                           "Task-2 spec: 'accept the first snapshot per start() invocation as the reveal even when empty-from-cache'.")
        XCTAssertTrue(vm.entries.isEmpty,
                      "New spec: the first empty-from-cache snapshot sets entries=[] (honest empty day) at reveal time.")
        XCTAssertEqual(vm.loadedDay, testDay,
                       "New spec: loadedDay is set to the started day on the first reveal so the View renders the populated (empty) page.")
    }

    func test_start_firstEmptyCacheThenServerEntries_loadedOnFirst_entriesOnServer_perOfflineFirstReveal() async {
        let entry = DiaryEntry.makeMock(day: "2026-05-27", meal: .breakfast)
        let (stream, continuation) = makeStreamPair()
        let vm = makeVM(stream: stream)

        let startTask = Task { await vm.start(uid: testUID, day: testDay) }
        defer { startTask.cancel() }

        await Task.yield()

        continuation.yield(DiaryEntriesSnapshot(entries: [], isFromCache: true))
        await pollUntil(timeout: 1.0) { vm.phase == .loaded }
        XCTAssertEqual(vm.phase, .loaded, "New spec: first empty-from-cache snapshot already revealed (offline-first first reveal)")
        XCTAssertTrue(vm.entries.isEmpty, "Pre-condition: first reveal carried zero entries")

        continuation.yield(DiaryEntriesSnapshot(entries: [entry], isFromCache: false))

        await pollUntil(timeout: 1.0) { vm.entries.count == 1 }

        XCTAssertEqual(vm.phase, .loaded,
                       "New spec: phase stays .loaded once revealed.")
        XCTAssertEqual(vm.entries.count, 1,
                       "New spec: a later authoritative server snapshot still propagates its entries after a first empty reveal.")
        XCTAssertEqual(vm.entries.first?.meal, .breakfast,
                       "New spec: entries.first.meal equals the yielded server entry's meal.")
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
                           "Feature spec: a non-empty cache snapshot satisfies !isFromCache || !entries.isEmpty " +
                           "so it is authoritative — no need to wait for the server.")
        XCTAssertEqual(vm.entries.count, 1,
                       "Reveal heuristic step 4: entries reflects the warm-cache snapshot.")
        XCTAssertEqual(vm.entries.first?.meal, .lunch,
                       "Reveal heuristic step 4: entries.first.meal matches the yielded warm-cache entry.")
    }

    func test_start_serverEmptySnapshot_phaseBecomesLoaded_entriesIsEmpty_perRevealHeuristic() async {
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
                           "the user simply has no food logged yet for this day.")
        XCTAssertTrue(vm.entries.isEmpty,
                      "New spec: server-empty (isFromCache==false, entries==[]) is authoritative — sets entries=[] " +
                          "and phase=.loaded. Honest empty / delete-all path.")
    }

    func test_start_reflectLatestAuthoritativeOrNonEmptySnapshot_emptyFromCacheInMiddleIsIgnored_perNewSpec() async {
        let entryA = DiaryEntry.makeMock(day: "2026-05-27", meal: .breakfast)
        let entryB = DiaryEntry.makeMock(day: "2026-05-27", meal: .dinner)
        let (stream, continuation) = makeStreamPair()
        let vm = makeVM(stream: stream)

        let startTask = Task { await vm.start(uid: testUID, day: testDay) }
        defer { startTask.cancel() }

        await Task.yield()

        continuation.yield(DiaryEntriesSnapshot(entries: [entryA], isFromCache: false))
        await pollUntil(timeout: 1.0) { vm.phase == .loaded }
        XCTAssertEqual(vm.entries.count, 1, "Pre-condition: first server snapshot landed with entryA")

        continuation.yield(DiaryEntriesSnapshot(entries: [], isFromCache: true))
        try? await Task.sleep(for: .milliseconds(50))

        XCTAssertEqual(vm.entries.count, 1,
                       "New spec: an empty-from-cache snapshot (isFromCache==true && entries==[]) is IGNORED after " +
                           "entries are already populated. entries must NOT be blanked to []. " +
                           "Bug guard: 'No food logged' flash on day-switch is caused by this blank — the new spec prevents it.")

        continuation.yield(DiaryEntriesSnapshot(entries: [entryB], isFromCache: false))
        await pollUntil(timeout: 1.0) { vm.entries.count == 1 && vm.entries.first?.meal == .dinner }

        XCTAssertEqual(vm.entries.count, 1,
                       "New spec: the final server-nonempty snapshot (entryB) replaces entries. entries has one element.")
        XCTAssertEqual(vm.entries.first?.meal, .dinner,
                       "New spec: entries reflects snapshot B (dinner), not snapshot A (breakfast). " +
                           "The empty-from-cache in the middle was correctly ignored, not applied.")
    }

    func test_start_emptyFromCacheAfterNonEmptyAuthoritative_entriesRetainedNotBlanked_perNewSpec() async {
        let entryA = DiaryEntry.makeMock(day: "2026-05-27", meal: .lunch)
        let (stream, continuation) = makeStreamPair()
        let vm = makeVM(stream: stream)

        let startTask = Task { await vm.start(uid: testUID, day: testDay) }
        defer { startTask.cancel() }

        await Task.yield()

        continuation.yield(DiaryEntriesSnapshot(entries: [entryA], isFromCache: false))
        await pollUntil(timeout: 1.0) { vm.phase == .loaded }
        XCTAssertEqual(vm.entries.count, 1, "Pre-condition: loaded with entries=[entryA]")
        XCTAssertEqual(vm.entries.first?.meal, .lunch, "Pre-condition: first entry is lunch")

        continuation.yield(DiaryEntriesSnapshot(entries: [], isFromCache: true))
        try? await Task.sleep(for: .milliseconds(50))

        XCTAssertEqual(vm.phase, .loaded,
                       "New spec: phase stays .loaded — an empty-from-cache snapshot cannot regress phase.")
        XCTAssertEqual(vm.entries.count, 1,
                       "New spec: after a non-empty authoritative snapshot sets entries=A (loaded), a subsequent " +
                           "empty-from-cache snapshot MUST leave entries==A. entries must NOT be blanked. " +
                           "Spec source: feature spec 'empty-from-cache snapshot is IGNORED — entries is NOT changed'.")
        XCTAssertEqual(vm.entries.first?.meal, .lunch,
                       "New spec: entries.first.meal is still .lunch — the cached-empty snapshot was not applied.")
    }

    func test_start_daySwitch_loadingNotBlankedOnStart_thenDayBFirstEmptyCacheRevealsDayB_perOfflineFirstReveal() async {
        let entryA = DiaryEntry.makeMock(day: "2026-05-27", meal: .breakfast)
        let entryB = DiaryEntry.makeMock(day: "2026-05-28", meal: .dinner)

        let (streamA, continuationA) = makeStreamPair()
        let (streamB, continuationB) = makeStreamPair()

        var callCount = 0
        let vm = CaloriesDayViewModel { _, _ in
            callCount += 1
            if callCount == 1 {
                return streamA
            } else {
                return streamB
            }
        }

        let startTaskA = Task { await vm.start(uid: testUID, day: testDay) }
        defer { startTaskA.cancel() }

        await Task.yield()

        continuationA.yield(DiaryEntriesSnapshot(entries: [entryA], isFromCache: false))
        await pollUntil(timeout: 1.0) { vm.phase == .loaded }

        XCTContext.runActivity(named: "Pre-condition: day-A loaded with entries=[entryA]") { _ in
            XCTAssertEqual(vm.entries.count, 1, "Day-A authoritative snapshot loaded: one entry")
            XCTAssertEqual(vm.entries.first?.meal, .breakfast, "Day-A entry is breakfast")
        }

        let startTaskB = Task { await vm.start(uid: testUID, day: dayB) }
        defer { startTaskB.cancel() }

        await Task.yield()

        XCTContext.runActivity(named: "Assert phase returns to .loading on second start(), entries not blanked yet") { _ in
            XCTAssertEqual(vm.phase, .loading,
                           "New spec: calling start() again sets phase=.loading but does NOT blank entries on the start() call itself. " +
                               "Spec source: 'start() sets phase=.loading; entries stay as-is until the new day's first snapshot reveals'.")
            XCTAssertEqual(vm.entries.count, 1,
                           "New spec: entries are NOT blanked by the start() call itself. Day-A entries [entryA] are still present " +
                               "until the new day's first snapshot arrives.")
            XCTAssertEqual(vm.entries.first?.meal, .breakfast,
                           "New spec: entries.first is still day-A breakfast entry until the day-B reveal.")
        }

        continuationB.yield(DiaryEntriesSnapshot(entries: [], isFromCache: true))
        await pollUntil(timeout: 1.0) { vm.loadedDay == dayB }

        XCTContext.runActivity(named: "Assert day-B FIRST empty-from-cache snapshot reveals day-B empty") { _ in
            XCTAssertEqual(vm.phase, .loaded,
                           "New spec: the FIRST snapshot for the freshly-started day-B is REVEALED even when empty-from-cache. " +
                               "Task-2 spec: 'accept the first snapshot per start() as the reveal even when empty-from-cache'. " +
                               "The day-switch blank-flash that aa7443e guarded against is now prevented at the VIEW layer " +
                               "(CaloriesView holds its own displayedDay/displayedEntries and only slides the new populated page in " +
                               "once loadedDay==selectedDay), NOT by withholding the VM reveal.")
            XCTAssertTrue(vm.entries.isEmpty,
                          "New spec: day-B's first empty-from-cache snapshot sets entries=[] at reveal — the honest empty day-B page.")
            XCTAssertEqual(vm.loadedDay, dayB,
                           "New spec: loadedDay is now day-B so the View can swap to the day-B page.")
        }

        continuationB.yield(DiaryEntriesSnapshot(entries: [entryB], isFromCache: false))
        await pollUntil(timeout: 1.0) { vm.entries.first?.meal == .dinner }

        XCTContext.runActivity(named: "Assert entries swapped to day-B after authoritative snapshot") { _ in
            XCTAssertEqual(vm.phase, .loaded,
                           "New spec: day-B authoritative non-empty snapshot keeps .loaded.")
            XCTAssertEqual(vm.entries.count, 1,
                           "New spec: entries replaced by day-B authoritative snapshot: one entry.")
            XCTAssertEqual(vm.entries.first?.meal, .dinner,
                           "New spec: entries.first is day-B dinner entry, confirming the swap from day-A breakfast.")
        }
    }

    func test_start_dayBFirstEmptyCacheRevealsEmpty_thenLaterEmptyCacheAfterNonEmptyDoesNotBlank_perAntiBlankingGuard() async {
        let entry = DiaryEntry.makeMock(day: "2026-05-27", meal: .lunch)
        let (stream, continuation) = makeStreamPair()
        let vm = makeVM(stream: stream)

        let startTask = Task { await vm.start(uid: testUID, day: testDay) }
        defer { startTask.cancel() }

        await Task.yield()

        continuation.yield(DiaryEntriesSnapshot(entries: [], isFromCache: true))
        await pollUntil(timeout: 1.0) { vm.phase == .loaded }
        XCTContext.runActivity(named: "First empty-from-cache reveals empty (offline-first first reveal)") { _ in
            XCTAssertEqual(vm.phase, .loaded, "First empty-from-cache snapshot reveals")
            XCTAssertTrue(vm.entries.isEmpty, "First reveal carried zero entries")
        }

        continuation.yield(DiaryEntriesSnapshot(entries: [entry], isFromCache: false))
        await pollUntil(timeout: 1.0) { vm.entries.count == 1 }
        XCTContext.runActivity(named: "Server snapshot populates entries (now a day with revealed entries)") { _ in
            XCTAssertEqual(vm.entries.count, 1, "Authoritative server snapshot sets entries=[entry]")
            XCTAssertEqual(vm.entries.first?.meal, .lunch, "Entry is lunch")
        }

        continuation.yield(DiaryEntriesSnapshot(entries: [], isFromCache: true))
        try? await Task.sleep(for: .milliseconds(50))
        XCTContext.runActivity(named: "Anti-blanking guard preserved: empty-from-cache AFTER a non-empty reveal is ignored") { _ in
            XCTAssertEqual(vm.entries.count, 1,
                           "Spec: the aa7443e anti-blanking guard is PRESERVED for snapshots arriving AFTER a non-empty reveal — " +
                               "once a day has revealed non-empty entries, a later empty-from-cache snapshot must NOT blank it. " +
                               "Task-2 spec: 'apply the isFromCache && entries.isEmpty skip only to snapshots after a non-empty reveal'.")
            XCTAssertEqual(vm.entries.first?.meal, .lunch,
                           "Spec: entries.first is still .lunch — the post-reveal empty-from-cache snapshot was ignored, not applied.")
        }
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
                           "Feature spec: the guard condition 'if phase == .loading' in the implementation means " +
                           "the flip is one-directional.")
    }

    func test_start_safetyTimeout_phaseBecomesLoaded_entriesIsEmpty_afterTimeoutElapses_withNoSnapshotAtAll() async {
        let (stream, continuation) = makeStreamPair()
        let vm = CaloriesDayViewModel(observe: { _, _ in stream }, safetyTimeout: .milliseconds(50))

        let startTask = Task { await vm.start(uid: testUID, day: testDay) }
        defer { startTask.cancel() }
        defer { continuation.finish() }

        await Task.yield()

        XCTContext.runActivity(named: "Assert phase is .loading before safety timeout elapses, with no snapshot yet") { _ in
            XCTAssertEqual(vm.phase, .loading,
                           "Phase must stay .loading before the 50 ms safety timeout when NO snapshot has arrived at all. " +
                               "New spec note: an empty-from-cache snapshot would now reveal on FIRST arrival (offline-first " +
                               "first reveal), so this test withholds every snapshot to exercise the timeout fallback in isolation.")
        }

        await pollUntil(timeout: 1.0) { vm.phase == .loaded }

        XCTContext.runActivity(named: "Assert phase is .loaded and entries is empty after safety timeout") { _ in
            XCTAssertEqual(vm.phase, .loaded,
                           "Safety-timeout spec: phase MUST flip from .loading to .loaded after safetyTimeout elapses " +
                               "with no authoritative snapshot. Injected timeout = 50 ms. " +
                               "Source: feature spec 'safety timeout firing with no authoritative snapshot reveals EMPTY'.")
            XCTAssertTrue(vm.entries.isEmpty,
                          "New spec: safety timeout sets entries=[] AND phase=.loaded. " +
                              "Spec source: 'Safety timeout firing with no authoritative snapshot now reveals EMPTY: " +
                              "sets entries=[] AND phase=.loaded'. entries must be [] after timeout, not stale prior data.")
        }
    }
}
