import Foundation

nonisolated struct WeighInReminder: Codable, Equatable, RawRepresentable {

    nonisolated enum Frequency: String, CaseIterable, Identifiable {

        case daily
        case weekly
        case monthly
        case custom

        var id: String {
            rawValue
        }

        var title: String {
            switch self {
            case .daily: String(localized: "Daily")
            case .weekly: String(localized: "Weekly")
            case .monthly: String(localized: "Monthly")
            case .custom: String(localized: "Custom")
            }
        }
    }

    nonisolated enum CustomUnit: String, CaseIterable, Codable, Identifiable {

        case days
        case weeks

        var id: String {
            rawValue
        }

        func title(count: Int) -> String {
            let phrase = switch self {
            case .days: String(localized: "\(count) days")
            case .weeks: String(localized: "\(count) weeks")
            }
            return phrase.trimmingCharacters(in: .decimalDigits.union(.whitespaces))
        }
    }

    nonisolated enum Cadence: Codable, Equatable {

        case daily
        case weekly(weekday: Int)
        case monthly
        case everyDays(Int)
        case everyWeeks(Int)

        static func make(
            frequency: Frequency,
            weekday: Int,
            customCount: Int,
            customUnit: CustomUnit
        ) -> Cadence {
            switch frequency {
            case .daily: .daily
            case .weekly: .weekly(weekday: weekday)
            case .monthly: .monthly
            case .custom:
                switch customUnit {
                case .days: .everyDays(customCount)
                case .weeks: .everyWeeks(customCount)
                }
            }
        }

        var frequency: Frequency {
            switch self {
            case .daily: .daily
            case .weekly: .weekly
            case .monthly: .monthly
            case .everyDays, .everyWeeks: .custom
            }
        }

        var weekday: Int? {
            switch self {
            case let .weekly(day): day
            case .daily, .monthly, .everyDays, .everyWeeks: nil
            }
        }

        var customCount: Int? {
            switch self {
            case let .everyDays(count), let .everyWeeks(count): count
            case .daily, .weekly, .monthly: nil
            }
        }

        var customUnit: CustomUnit? {
            switch self {
            case .everyDays: .days
            case .everyWeeks: .weeks
            case .daily, .weekly, .monthly: nil
            }
        }
    }

    enum CodingKeys: String, CodingKey {
        case enabled
        case cadence
        case hour
        case minute
        case anchorDay
    }

    static let storageKey = "weighInReminder"
    static let customCountRange = 1...99
    static let defaultHour = 9
    static let defaultMinute = 0

    var enabled: Bool
    var cadence: Cadence
    var hour: Int
    var minute: Int
    var anchorDay: CalendarDay

    init(enabled: Bool, cadence: Cadence, hour: Int, minute: Int, anchorDay: CalendarDay) {
        self.enabled = enabled
        self.cadence = cadence
        self.hour = hour
        self.minute = minute
        self.anchorDay = anchorDay
    }

    static func == (lhs: WeighInReminder, rhs: WeighInReminder) -> Bool {
        lhs.enabled == rhs.enabled
            && lhs.cadence == rhs.cadence
            && lhs.hour == rhs.hour
            && lhs.minute == rhs.minute
            && lhs.anchorDay == rhs.anchorDay
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        enabled = try container.decode(Bool.self, forKey: .enabled)
        cadence = try container.decode(Cadence.self, forKey: .cadence)
        hour = try container.decode(Int.self, forKey: .hour)
        minute = try container.decode(Int.self, forKey: .minute)
        anchorDay = try container.decode(CalendarDay.self, forKey: .anchorDay)
    }

    init?(rawValue: String) {
        guard let data = rawValue.data(using: .utf8),
              let decoded = try? JSONDecoder().decode(WeighInReminder.self, from: data) else { return nil }
        self = decoded
    }

    static var `default`: WeighInReminder {
        WeighInReminder(
            enabled: false,
            cadence: .daily,
            hour: defaultHour,
            minute: defaultMinute,
            anchorDay: .today()
        )
    }

    static func stored(in defaults: UserDefaults = .standard) -> WeighInReminder {
        guard let raw = defaults.string(forKey: storageKey),
              let decoded = WeighInReminder(rawValue: raw) else { return .default }
        return decoded
    }

    static func clearStored(in defaults: UserDefaults = .standard) {
        defaults.removeObject(forKey: storageKey)
    }

    var rawValue: String {
        guard let data = try? JSONEncoder().encode(self),
              let string = String(data: data, encoding: .utf8) else { return "" }
        return string
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(enabled, forKey: .enabled)
        try container.encode(cadence, forKey: .cadence)
        try container.encode(hour, forKey: .hour)
        try container.encode(minute, forKey: .minute)
        try container.encode(anchorDay, forKey: .anchorDay)
    }
}
