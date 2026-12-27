import Foundation

nonisolated struct TargetHistory: Equatable {

    struct Change: Equatable {
        let firstDay: CalendarDay
        let target: DayTarget
    }

    private let targets: [CalendarDay: DayTarget]

    init(_ targets: [CalendarDay: DayTarget] = [:]) {
        self.targets = targets
    }

    func target(on day: CalendarDay) -> DayTarget? {
        let firstDays = targets.keys.sorted()
        return (firstDays.last { $0 <= day } ?? firstDays.first).flatMap { targets[$0] }
    }

    func change(to target: DayTarget, on today: CalendarDay) -> Change? {
        guard let known = self.target(on: today) else {
            return Change(firstDay: today.adding(days: -1), target: target)
        }
        return known.isSame(as: target) ? nil : Change(firstDay: today, target: target)
    }
}
