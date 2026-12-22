import Foundation

nonisolated struct DayBalance: Equatable {

    let eaten: Double
    let goal: Double

    var difference: Double {
        Double(goal.wholeNumber - eaten.wholeNumber)
    }

    var isOver: Bool {
        goal > 0 && difference < 0
    }

    var amount: Double {
        abs(difference)
    }

    var fillFraction: Double {
        guard goal > 0 else { return 0 }
        return min(max(eaten / goal, 0), 1)
    }

    var overflowFraction: Double {
        isOver ? min(eaten / goal - 1, 1) : 0
    }

    var goalShareOfEaten: Double {
        isOver ? goal / eaten : 1
    }
}
