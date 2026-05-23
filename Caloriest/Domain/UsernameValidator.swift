import Foundation

nonisolated enum UsernameValidator {

    static let pattern = "^[a-z][a-z0-9_]{2,19}$"
    private static let regex: Regex<Substring>? = try? Regex(pattern)

    static func normalize(_ s: String) -> String {
        let lowered = s.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
        let filtered = lowered.unicodeScalars.filter { scalar in
            (scalar >= "a" && scalar <= "z") ||
                (scalar >= "0" && scalar <= "9") ||
                scalar == "_"
        }
        return String(String.UnicodeScalarView(filtered).prefix(20))
    }

    static func isWellFormed(_ s: String) -> Bool {
        guard let regex else { return false }
        return (try? regex.wholeMatch(in: s)) != nil
    }
}
