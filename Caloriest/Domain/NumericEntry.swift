import Foundation

nonisolated enum NumericEntry {

    static func isWrong(_ value: Double, in range: ClosedRange<Double>, finished: Bool) -> Bool {
        finished ? !range.contains(value) : value > range.upperBound
    }
}
