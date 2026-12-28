import CaloriestStore
import Foundation
import SwiftUI

nonisolated struct LiveRead<Value: Equatable & Sendable> {
    let query: ScreenQuery<Value>
    let empty: Value
}

nonisolated extension LiveRead {
    static func day(_ day: CalendarDay) -> LiveRead<[DiaryEntry]> {
        LiveRead<[DiaryEntry]>(query: ScreenQuery.day(day.row).map { $0.map(DiaryEntry.init) }, empty: [])
    }

    static var recentDiary: LiveRead<[DiaryEntry]> {
        LiveRead<[DiaryEntry]>(query: ScreenQuery.recentLines(limit: 200).map { $0.map(DiaryEntry.init) }, empty: [])
    }

    static var libraryFoods: LiveRead<[Food]> {
        LiveRead<[Food]>(query: ScreenQuery.libraryFoods().map { $0.map(Food.init) }, empty: [])
    }

    static var recipes: LiveRead<[Dish]> {
        LiveRead<[Dish]>(query: ScreenQuery.recipes().map { $0.map(Dish.init) }, empty: [])
    }

    static var recentIngredients: LiveRead<[Ingredient]> {
        LiveRead<[Ingredient]>(query: ScreenQuery.recentIngredients(limit: 50).map(Ingredient.recent), empty: [])
    }

    static var weights: LiveRead<[WeightEntry]> {
        LiveRead<[WeightEntry]>(query: ScreenQuery.weights().map { $0.map(WeightEntry.init) }, empty: [])
    }

    static var latestWeight: LiveRead<WeightEntry?> {
        LiveRead<WeightEntry?>(query: ScreenQuery.latestWeight().map { $0.map(WeightEntry.init) }, empty: nil)
    }

    static var measurements: LiveRead<[BodyMeasurements]> {
        LiveRead<[BodyMeasurements]>(query: ScreenQuery.measurements().map { $0.map(BodyMeasurements.init) }, empty: [])
    }

    static var profile: LiveRead<PrivateProfile?> {
        LiveRead<PrivateProfile?>(
            query: ScreenQuery.profile().with(.dailyTargets()).map { pair in
                pair.first.map { PrivateProfile($0, targets: pair.second) }
            },
            empty: nil
        )
    }

    static func loggedDays(from first: CalendarDay, through last: CalendarDay) -> LiveRead<Set<CalendarDay>> {
        LiveRead<Set<CalendarDay>>(
            query: ScreenQuery.loggedDays(in: first.row...last.row).map { Set($0.map(CalendarDay.init)) },
            empty: []
        )
    }

    static var hasReceivedRecipes: LiveRead<Bool> {
        LiveRead<Bool>(query: .hasReceivedRecipes(), empty: false)
    }

    static var unsentChanges: LiveRead<Int> {
        LiveRead<Int>(query: .unsentChanges(), empty: 0)
    }
}

@propertyWrapper
struct Stored<Value: Equatable & Sendable>: DynamicProperty {
    @State private var live: LiveValue<Value>
    private let read: LiveRead<Value>

    init(_ read: LiveRead<Value>) {
        self.read = read
        _live = State(initialValue: LiveValue(read.empty))
    }

    var wrappedValue: Value {
        live.showOnce(read.query, from: LocalData.shared.store)
        return live.value
    }
}

nonisolated extension LocalData {
    func stream<Value>(_ read: LiveRead<Value>) -> AsyncStream<Value> {
        store.stream(read.query)
    }

    func value<Value>(_ read: LiveRead<Value>) async -> Value {
        (try? await store.read(read.query)) ?? read.empty
    }
}
