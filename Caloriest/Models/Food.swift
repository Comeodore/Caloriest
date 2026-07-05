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
    @ServerTimestamp var createdAt: Timestamp?
    @ServerTimestamp var updatedAt: Timestamp?
}

nonisolated enum FoodSource: String, Codable, CaseIterable {
    case userCreated
    case tk
    case zakaz
    case silpo
    case gemini
    case system

    private static let legacyTKProxy = "tkProxy"
    private static let legacyOpenFoodFacts = "openFoodFacts"

    init(from decoder: Decoder) throws {
        let raw = try decoder.singleValueContainer().decode(String.self)
        if raw == Self.legacyTKProxy || raw == Self.legacyOpenFoodFacts {
            self = .tk
            return
        }
        guard let resolved = FoodSource(rawValue: raw) else {
            self = .system
            return
        }
        self = resolved
    }
}
