import Foundation
import OSLog

@Observable
final nonisolated class CaloriesDayViewModel {

    typealias ObserveEntries = @Sendable (String, CalendarDay) -> AsyncStream<[DiaryEntry]>

    private static let logger: Logger = .caloriest(.diary)
    private static let pauseAfterFailure: Duration = .seconds(1)

    private(set) var entries: [DiaryEntry] = []
    private(set) var loadedDay: CalendarDay?

    private let observe: ObserveEntries

    init(observe: @escaping ObserveEntries = { _, day in DiaryRepository().observeEntries(day: day) }) {
        self.observe = observe
    }

    @MainActor
    func start(uid: String, day: CalendarDay) async {
        while !Task.isCancelled {
            for await latest in observe(uid, day) {
                entries = latest
                loadedDay = day
            }
            guard !Task.isCancelled else { return }
            Self.logger.error("[Diary] the day could not be read, reading it again")
            try? await Task.sleep(for: Self.pauseAfterFailure)
        }
    }
}
