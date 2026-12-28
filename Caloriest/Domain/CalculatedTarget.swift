import Foundation

nonisolated struct CalculatedTarget: Equatable {

    let kcal: Int
    let forKg: Double
    let isRaisedToFloor: Bool

    var target: DayTarget {
        .calculated(kcal: kcal)
    }
}
