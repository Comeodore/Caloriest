import CaloriestShared
import Foundation
import OSLog

@MainActor
final class UITestDiaryStore {

    static let shared = UITestDiaryStore()

    private static let logger: Logger = .caloriest(.appLifecycle)

    private var entries: [DiaryEntry] = []
    private var seededDays: Set<String> = []
    private var coldPendingDays: Set<String> = []
    private var observers: [UUID: (day: String, continuation: AsyncStream<[DiaryEntry]>.Continuation)] = [:]

    private init() {}

    func reset() {
        entries = []
        seededDays = []
        coldPendingDays = []
        for (_, observer) in observers {
            observer.continuation.finish()
        }
        observers = [:]
        Self.logger.info("[App] UITestDiaryStore.reset")
    }

    func seedFixtureIfNeeded(day: String) {
        let wantLarge = UITestEnvironment.shouldSeedDiaryFixtureLarge
        let wantSmall = UITestEnvironment.shouldSeedDiaryFixture
        guard wantLarge || wantSmall else { return }
        guard !seededDays.contains(day) else { return }
        seededDays.insert(day)
        let fixture = wantLarge
            ? UITestEnvironment.diaryFixtureLarge(day: day)
            : UITestEnvironment.diaryFixture(day: day)

        let coldDelayMs = UITestEnvironment.coldDayDelayMs
        if coldDelayMs > 0 {
            coldPendingDays.insert(day)
            Self.logger
                .info("[App] UITestDiaryStore.coldSeedScheduled day=\(day, privacy: .public) delayMs=\(coldDelayMs, privacy: .public)")
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(coldDelayMs))
                self.coldPendingDays.remove(day)
                self.entries.append(contentsOf: fixture)
                Self.logger
                    .info("[App] UITestDiaryStore.coldSeed day=\(day, privacy: .public) total=\(self.entries.count, privacy: .public)")
                self.broadcast(day: day)
            }
            return
        }

        entries.append(contentsOf: fixture)
        Self.logger
            .info("[App] UITestDiaryStore.seed day=\(day, privacy: .public) total=\(self.entries.count, privacy: .public)")
        broadcast(day: day)
    }

    func applyFoodEdit(foodIdPath: String, name: String, brand: String?) {
        var touchedDays: Set<String> = []
        for index in entries.indices where entries[index].foodId == foodIdPath {
            entries[index].name = name
            entries[index].brand = brand
            touchedDays.insert(entries[index].day)
        }
        Self.logger.info("[App] UITestDiaryStore.applyFoodEdit foodId=\(foodIdPath, privacy: .private)")
        for day in touchedDays {
            broadcast(day: day)
        }
    }

    func delete(entryId: String) {
        let day = entries.first { $0.id == entryId }?.day ?? ""
        entries.removeAll { $0.id == entryId }
        Self.logger.info("[App] UITestDiaryStore.delete id=\(entryId, privacy: .private)")
        if !day.isEmpty { broadcast(day: day) }
    }

    func update(entryId: String, grams: Double, cachedMacros: CachedMacros, name: String, brand: String?) {
        for index in entries.indices where entries[index].id == entryId {
            entries[index].grams = grams
            entries[index].cachedMacros = cachedMacros
            entries[index].name = name
            entries[index].brand = brand
        }
        let day = entries.first { $0.id == entryId }?.day ?? ""
        Self.logger
            .info(
                "[App] UITestDiaryStore.update id=\(entryId, privacy: .private) grams=\(grams, privacy: .public)"
            )
        if !day.isEmpty { broadcast(day: day) }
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
            if !coldPendingDays.contains(day) {
                continuation.yield(snapshot(day: day))
            }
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
