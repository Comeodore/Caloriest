import XCTest
@testable import Caloriest

@MainActor
final class CaloriesDayViewModelTests: BaseTestCase {

    private let testDay = CalendarDay(year: 2026, month: 5, day: 27)
    private let dayB = CalendarDay(year: 2026, month: 5, day: 28)
    private let testUID = "test-uid-caloriesday"

    private typealias StreamPair = (
        stream: AsyncStream<[DiaryEntry]>,
        continuation: AsyncStream<[DiaryEntry]>.Continuation
    )

    private func makeStreamPair() -> StreamPair {
        var cap: AsyncStream<[DiaryEntry]>.Continuation!
        let stream = AsyncStream<[DiaryEntry]> { continuation in
            cap = continuation
        }
        return (stream, cap)
    }

    func test_anotherDay_showsItsOwnEntries_andAnEmptyDayOpensAtOnce() async {
        let entryA = DiaryEntry.makeMock(meal: .breakfast)
        let entryB = DiaryEntry.makeMock(meal: .dinner)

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

        continuationA.yield([entryA])
        await pollUntil(timeout: 1.0) { vm.loadedDay == testDay }

        XCTContext.runActivity(named: "Pre-condition: day-A loaded with entries=[entryA]") { _ in
            XCTAssertEqual(vm.entries.count, 1, "Day-A authoritative snapshot loaded: one entry")
            XCTAssertEqual(vm.entries.first?.meal, .breakfast, "Day-A entry is breakfast")
        }

        let startTaskB = Task { await vm.start(uid: testUID, day: dayB) }
        defer { startTaskB.cancel() }

        await Task.yield()

        XCTContext.runActivity(named: "Assert day-A stays loaded on second start(), entries not blanked yet") { _ in
            XCTAssertEqual(vm.loadedDay, testDay, "Until day-B answers, the loaded day is still day-A.")
            XCTAssertEqual(vm.entries.count, 1,
                           "entries are NOT blanked by the start() call itself. Day-A entries [entryA] are still " +
                               "present until the new day's first snapshot arrives.")
            XCTAssertEqual(vm.entries.first?.meal, .breakfast,
                           "entries.first is still day-A breakfast entry until the day-B reveal.")
        }

        continuationB.yield([])
        await pollUntil(timeout: 1.0) { vm.loadedDay == dayB }

        XCTContext.runActivity(named: "Assert day-B FIRST empty-from-cache snapshot reveals day-B empty") { _ in
            XCTAssertTrue(vm.entries.isEmpty,
                          "Day-B's first empty-from-cache snapshot sets entries=[] at reveal — the honest empty day-B page.")
            XCTAssertEqual(vm.loadedDay, dayB,
                           "loadedDay is now day-B so the View can swap to the day-B page.")
        }

        continuationB.yield([entryB])
        await pollUntil(timeout: 1.0) { vm.entries.first?.meal == .dinner }

        XCTContext.runActivity(named: "Assert entries swapped to day-B after authoritative snapshot") { _ in
            XCTAssertEqual(vm.entries.count, 1,
                           "entries replaced by day-B authoritative snapshot: one entry.")
            XCTAssertEqual(vm.entries.first?.meal, .dinner,
                           "entries.first is day-B dinner entry, confirming the swap from day-A breakfast.")
        }
    }
}
