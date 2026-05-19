import Foundation
@preconcurrency import FirebaseFirestore

struct PrivateProfile: Codable, Sendable, Equatable {
    @DocumentID var id: String?

    var sex: Sex
    var dateOfBirth: Timestamp
    var heightCm: Double
    var activity: ActivityLevel
    var goal: Goal

    var pacePerWeekKg: Double?

    var targetKg: Double?

    var deficitPct: Double?

    var macroSplit: MacroSplit

    @ServerTimestamp var updatedAt: Timestamp?
}
