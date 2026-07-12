@preconcurrency import FirebaseFirestore
import Foundation

struct Food: Codable, Identifiable, Equatable {

    @DocumentID var id: String?
    var name: String
    var brand: String?
    var barcode: String?
    var per100g: CachedMacros
    var defaultServingG: Double?
    var source: FoodSource
    var isLiquid: Bool?
    var emoji: String?
    var imageURL: String?
    @ServerTimestamp var createdAt: Timestamp?
    @ServerTimestamp var updatedAt: Timestamp?
}

nonisolated enum FoodSource: String, Codable, CaseIterable {
    case userCreated
    case zakaz
    case silpo
    case off
    case gemini
}
