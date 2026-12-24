import Foundation

nonisolated struct SearchQuery: Equatable {

    private static let apostrophes = CharacterSet(charactersIn: "'\u{2019}\u{2018}\u{02BC}`\u{00B4}")

    private let words: [String]

    init(_ text: String) {
        words = Self.simplified(text)
            .components(separatedBy: .whitespacesAndNewlines)
            .filter { !$0.isEmpty }
    }

    var isEmpty: Bool {
        words.isEmpty
    }

    func matches(_ fields: String?...) -> Bool {
        matches(folded: Self.folded(fields))
    }

    func matches(folded text: String) -> Bool {
        guard !isEmpty else { return false }
        return words.allSatisfy(text.contains)
    }

    static func folded(_ fields: [String?]) -> String {
        simplified(fields.compactMap(\.self).joined(separator: " "))
    }

    private static func simplified(_ text: String) -> String {
        text
            .components(separatedBy: apostrophes)
            .joined()
            .folding(options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive], locale: nil)
            .replacingOccurrences(of: "ґ", with: "г")
    }
}
