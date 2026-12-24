import Foundation

nonisolated struct WeightEntry: Identifiable, Equatable {
    var id: String?
    var kg: Double
    var updatedAt: Date?
}
