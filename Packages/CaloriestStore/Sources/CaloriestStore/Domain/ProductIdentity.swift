import Foundation

nonisolated extension String {

    var trimmedNonEmpty: String? {
        let value = trimmingCharacters(in: .whitespacesAndNewlines)
        return value.isEmpty ? nil : value
    }
}

nonisolated enum Barcode {

    static func gtin14(_ raw: String?) -> String? {
        guard let code = raw?.trimmedNonEmpty, code.wholeMatch(of: #/[0-9]{1,14}/#) != nil else { return nil }
        return String(repeating: "0", count: 14 - code.count) + code
    }
}

nonisolated enum ProductIdentity {

    static func key(name: String, brand: String?) -> String {
        normalized(name) + "|" + normalized(brand ?? "")
    }

    private static func normalized(_ value: String) -> String {
        value.lowercased().split(whereSeparator: \.isWhitespace).joined(separator: " ")
    }
}
