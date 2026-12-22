import Foundation

nonisolated struct TargetHistory: Codable, Equatable {

    struct Change: Equatable {
        let firstDay: CalendarDay
        let target: DayTarget
    }

    private struct DayKey: CodingKey {
        let stringValue: String
        let intValue: Int? = nil

        init(stringValue: String) {
            self.stringValue = stringValue
        }

        init?(intValue: Int) {
            nil
        }
    }

    private let targets: [CalendarDay: DayTarget]

    init(_ targets: [CalendarDay: DayTarget] = [:]) {
        self.targets = targets
    }

    init(from decoder: Decoder) {
        var readable: [CalendarDay: DayTarget] = [:]
        if let container = try? decoder.container(keyedBy: DayKey.self) {
            for key in container.allKeys {
                guard let day = CalendarDay(iso: key.stringValue),
                      let target = try? container.decode(DayTarget.self, forKey: key),
                      target.kcal > 0 else { continue }
                readable[day] = target
            }
        }
        self.init(readable)
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: DayKey.self)
        for (day, target) in targets {
            try container.encode(target, forKey: DayKey(stringValue: day.iso))
        }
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
