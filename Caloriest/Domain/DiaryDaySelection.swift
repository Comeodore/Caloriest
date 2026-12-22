import Foundation

nonisolated struct DiaryDaySelection: Equatable {

    static let quietInterval: TimeInterval = 3600

    private(set) var day: CalendarDay
    private var today: CalendarDay
    private var chosenOn: CalendarDay
    private var lastUse: Date

    init(today: CalendarDay, at now: Date) {
        day = today
        self.today = today
        chosenOn = today
        lastUse = now
    }

    mutating func choose(_ newDay: CalendarDay, at now: Date) {
        day = newDay
        chosenOn = today
        lastUse = now
    }

    mutating func noteUse(at now: Date) {
        lastUse = now
    }

    mutating func follow(today newToday: CalendarDay, at now: Date) {
        let wasOnToday = day == today
        let returnsAfterTheNight = chosenOn != newToday && now.timeIntervalSince(lastUse) >= Self.quietInterval
        today = newToday
        guard wasOnToday || returnsAfterTheNight else { return }
        day = newToday
        chosenOn = newToday
    }
}
