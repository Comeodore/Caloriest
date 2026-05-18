import Foundation
import FirebaseFirestore

struct Food: Codable, Identifiable, Sendable, Equatable {
    @DocumentID var id: String?

    var name: String

    var brand: String?

    var barcode: String?

    var per100g: CachedMacros

    var defaultServingG: Double?

    var source: FoodSource

    @ServerTimestamp var createdAt: Timestamp?
    @ServerTimestamp var updatedAt: Timestamp?
}

enum FoodSource: String, Codable, Sendable, CaseIterable, Hashable {
    case userCreated
    case openFoodFacts
    case system
}
