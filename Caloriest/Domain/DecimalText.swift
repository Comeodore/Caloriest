import Foundation

nonisolated enum DecimalText {

    private static let canonicalSeparator = "."

    static func shown(_ canonical: String, locale: Locale = .current) -> String {
        guard let separator = locale.decimalSeparator else { return canonical }
        return canonical.replacingOccurrences(of: canonicalSeparator, with: separator)
    }

    static func canonical(_ shown: String, locale: Locale = .current) -> String {
        guard let separator = locale.decimalSeparator else { return shown }
        return shown.replacingOccurrences(of: separator, with: canonicalSeparator)
    }
}
