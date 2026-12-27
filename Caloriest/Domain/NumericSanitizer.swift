import Foundation

nonisolated enum NumericSanitizer {

    static func sanitize(_ raw: String, precision: Int) -> String {
        let normalized = raw.replacingOccurrences(of: ",", with: ".")
        if precision <= 0 {
            let intPart = normalized
                .split(separator: ".", maxSplits: 1, omittingEmptySubsequences: false)
                .first
                .map(String.init) ?? normalized
            return wholePart(intPart)
        }
        let allowed = normalized.filter { $0.isNumber || $0 == "." }
        guard let dotIndex = allowed.firstIndex(of: ".") else {
            return wholePart(allowed)
        }
        let head = wholePart(String(allowed[..<dotIndex]))
        let tail = String(allowed[allowed.index(after: dotIndex)...]).digitsOnly.prefix(precision)
        return head + "." + String(tail)
    }

    static func wholeDigits(in raw: String) -> Int {
        let whole = raw.replacingOccurrences(of: ",", with: ".").prefix { $0 != "." }
        return String(whole).digitsOnly.drop { $0 == "0" }.count
    }

    private static func wholePart(_ raw: String) -> String {
        let digits = raw.digitsOnly
        let significant = digits.drop { $0 == "0" }
        guard !significant.isEmpty else { return String(digits.prefix(1)) }
        return String(significant)
    }
}
