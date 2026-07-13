import Foundation

nonisolated extension String {

    var trimmed: String {
        trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var trimmedNonEmpty: String? {
        let value = trimmed
        return value.isEmpty ? nil : value
    }

    var digitsOnly: String {
        filter(\.isNumber)
    }

    func withBrandPrefix(_ brand: String?) -> String {
        guard let brand = brand?.trimmedNonEmpty else { return self }
        return "\(brand) · \(self)"
    }
}
