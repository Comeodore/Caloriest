import Foundation
import FirebaseFirestore

struct PrivateProfile: Codable, Sendable, Equatable {
    @DocumentID var id: String?

    var sex: Sex
    var dateOfBirth: Timestamp
    var heightCm: Double
    var activity: ActivityLevel
    var goal: Goal

    var deficitPct: Double

    var macroSplit: MacroSplit

    var targetKg: Double?

    @ServerTimestamp var updatedAt: Timestamp?
}
