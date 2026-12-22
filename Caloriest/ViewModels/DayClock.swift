import Foundation

@Observable
final nonisolated class DayClock {

    private(set) var today: CalendarDay

    private let now: () -> Date

    init(now: @escaping () -> Date = AppClock.now) {
        self.now = now
        today = .today(at: now())
    }

    func refresh() {
        let current = CalendarDay.today(at: now())
        guard current != today else { return }
        today = current
    }

    @MainActor
    func run() async {
        while !Task.isCancelled {
            refresh()
            try? await Task.sleep(for: AppClock.checkInterval)
        }
    }

    func caption(for day: CalendarDay) -> String? {
        day == today ? nil : day.title(relativeTo: today)
    }
}
