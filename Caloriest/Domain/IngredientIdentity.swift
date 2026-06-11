import Foundation

nonisolated struct IngredientIdentity: Hashable {

    var barcode: String?
    var name: String
    var brand: String?

    var normalizedNameBrandKey: String {
        Self.normalized(name) + "|" + Self.normalized(brand ?? "")
    }

    func matches(_ other: IngredientIdentity) -> Bool {
        if let lhs = barcode?.trimmedNonEmpty, let rhs = other.barcode?.trimmedNonEmpty {
            return lhs == rhs
        }
        return normalizedNameBrandKey == other.normalizedNameBrandKey
    }

    static func normalized(_ value: String) -> String {
        value.lowercased().split(whereSeparator: \.isWhitespace).joined(separator: " ")
    }
}
