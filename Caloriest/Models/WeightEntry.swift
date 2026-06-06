@preconcurrency import FirebaseFirestore
import Foundation

struct WeightEntry: Codable, Identifiable, Equatable {

    @DocumentID var id: String?
    var kg: Double
    @ServerTimestamp var updatedAt: Timestamp?
}
