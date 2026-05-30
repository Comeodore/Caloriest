import CaloriestShared
import Foundation
import OSLog

@MainActor
final class UITestDiaryStore {

    static let shared = UITestDiaryStore()

    private static let logger = Logger(subsystem: "com.caloriest.app", category: "App.Lifecycle")

    private var entries: [DiaryEntry] = []
    private var seededDays: Set<String> = []
    private var observers: [UUID: (day: String, continuation: AsyncStream<[DiaryEntry]>.Continuation)] = [:]

    private init() {}

    func reset() {
        entries = []
        seededDays = []
        for (_, observer) in observers {
            observer.continuation.finish()
        }
        observers = [:]
        Self.logger.info("[App] UITestDiaryStore.reset")
    }

    func seedFixtureIfNeeded(day: String) {
        guard UITestEnvironment.shouldSeedDiaryFixture else { return }
        guard !seededDays.contains(day) else { return }
        seededDays.insert(day)
        entries.append(contentsOf: UITestEnvironment.diaryFixture(day: day))
        Self.logger
            .info("[App] UITestDiaryStore.seed day=\(day, privacy: .public) total=\(self.entries.count, privacy: .public)")
        broadcast(day: day)
    }

    func append(_ entry: DiaryEntry) {
        entries.append(entry)
        Self.logger
            .info(
                "[App] UITestDiaryStore.append day=\(entry.day, privacy: .public) meal=\(entry.meal.rawValue, privacy: .public) total=\(self.entries.count, privacy: .public)"
            )
        broadcast(day: entry.day)
    }

    func stream(day: String) -> AsyncStream<[DiaryEntry]> {
        AsyncStream { continuation in
            let token = UUID()
            observers[token] = (day, continuation)
            continuation.yield(snapshot(day: day))
            continuation.onTermination = { [weak self] _ in
                Task { @MainActor in
                    self?.observers.removeValue(forKey: token)
                }
            }
        }
    }

    private func snapshot(day: String) -> [DiaryEntry] {
        entries.filter { $0.day == day }
    }

    private func broadcast(day: String) {
        let snap = snapshot(day: day)
        for (_, observer) in observers where observer.day == day {
            observer.continuation.yield(snap)
        }
    }
}
