import Foundation

nonisolated struct TargetHistory: Equatable {

    private let targets: [CalendarDay: DayTarget]

    init(_ targets: [CalendarDay: DayTarget] = [:]) {
        self.targets = targets
    }

    var latest: DayTarget? {
        targets.keys.max().flatMap { targets[$0] }
    }

    func target(on day: CalendarDay) -> DayTarget? {
        let firstDays = targets.keys.sorted()
        return (firstDays.last { $0 <= day } ?? firstDays.first).flatMap { targets[$0] }
    }
}
