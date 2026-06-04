import CaloriestShared
import Foundation
import OSLog

@Observable
final nonisolated class CaloriesDayViewModel {

    enum Phase: Equatable {
        case loading
        case loaded
    }

    typealias ObserveEntries = @Sendable (String, CalendarDay) -> AsyncStream<DiaryEntriesSnapshot>

    private static let logger: Logger = .caloriest(.diary)

    private(set) var entries: [DiaryEntry] = []
    private(set) var phase: Phase = .loading
    private(set) var loadedDay: CalendarDay?

    private let observe: ObserveEntries
    private let safetyTimeout: Duration

    init(
        observe: @escaping ObserveEntries = { DiaryRepository().observeEntries(uid: $0, day: $1) },
        safetyTimeout: Duration = .milliseconds(2500)
    ) {
        self.observe = observe
        self.safetyTimeout = safetyTimeout
    }

    @MainActor
    func start(uid: String, day: CalendarDay) async {
        if RepositoryFactory.shouldUseUITestDiaryStore {
            UITestDiaryStore.shared.seedFixtureIfNeeded(day: day.iso)
            Self.logger
                .info("[Diary] CaloriesDayViewModel.uiTestStore day=\(day.iso, privacy: .public)")
            for await snapshot in UITestDiaryStore.shared.stream(day: day.iso) {
                entries = snapshot
                loadedDay = day
                phase = .loaded
            }
            return
        }

        phase = .loading
        Self.logger
            .info("[Diary] CaloriesDayViewModel.start uid=\(uid, privacy: .private) day=\(day.iso, privacy: .public)")

        let timeout = Task {
            try? await Task.sleep(for: safetyTimeout)
            guard !Task.isCancelled else { return }
            if phase == .loading {
                Self.logger
                    .notice("[Diary] CaloriesDayViewModel.safetyTimeout reveal empty day=\(day.iso, privacy: .public)")
                entries = []
                loadedDay = day
                phase = .loaded
            }
        }
        defer { timeout.cancel() }

        var hasRevealedNonEmpty = false

        for await snapshot in observe(uid, day) {
            let isEmptyFromCache = snapshot.isFromCache && snapshot.entries.isEmpty
            if isEmptyFromCache, hasRevealedNonEmpty {
                Self.logger
                    .info("[Diary] CaloriesDayViewModel.ignoreEmptyCache day=\(day.iso, privacy: .public)")
                continue
            }

            entries = snapshot.entries
            loadedDay = day
            if !snapshot.entries.isEmpty {
                hasRevealedNonEmpty = true
            }

            if phase == .loading {
                Self.logger
                    .info(
                        "[Diary] CaloriesDayViewModel.reveal day=\(day.iso, privacy: .public) cached=\(snapshot.isFromCache, privacy: .public) count=\(snapshot.entries.count, privacy: .public)"
                    )
                phase = .loaded
                timeout.cancel()
            }
        }
        Self.logger.info("[Diary] CaloriesDayViewModel.streamEnded day=\(day.iso, privacy: .public)")
    }
}
