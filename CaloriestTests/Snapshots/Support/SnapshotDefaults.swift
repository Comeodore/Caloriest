import Foundation
@testable import Caloriest

enum SnapshotDefaults {

    static let now = Date(timeIntervalSince1970: 1_794_996_000)

    private static let domain = UserDefaults.argumentDomain
    private static let launchArguments = UserDefaults.standard.volatileDomain(forName: domain)
    private static let untouched: [String: Any] = [
        "heroDetailsExpanded": false,
        "appearance": "system",
        NutritionBasis.storageKey: NutritionBasis.per100.rawValue,
        WeighInReminder.storageKey: WeighInReminder.default.rawValue
    ]

    static func fix() {
        replace(with: launchArguments.merging(untouched) { _, new in new })
        setClock(to: now)
    }

    static func release() {
        replace(with: launchArguments)
    }

    static func setClock(to moment: Date) {
        set("demoClockOffset", to: moment.timeIntervalSinceNow)
    }

    static func set(_ key: String, to value: Any) {
        var values = UserDefaults.standard.volatileDomain(forName: domain)
        values[key] = value
        replace(with: values)
    }

    private static func replace(with values: [String: Any]) {
        UserDefaults.standard.removeVolatileDomain(forName: domain)
        UserDefaults.standard.setVolatileDomain(values, forName: domain)
    }
}
