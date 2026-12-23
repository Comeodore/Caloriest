import Foundation

nonisolated struct DayBalance: Equatable {

    let eaten: Double
    let goal: Double

    var remaining: Double {
        Double(max(goal.wholeNumber - eaten.wholeNumber, 0))
    }

    var fillFraction: Double {
        guard goal > 0 else { return 0 }
        return min(max(eaten / goal, 0), 1)
    }
}
