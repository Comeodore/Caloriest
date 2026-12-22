import Foundation

nonisolated enum NumericSanitizer {

    static func sanitize(_ raw: String, maxIntDigits: Int, precision: Int) -> String {
        let normalized = raw.replacingOccurrences(of: ",", with: ".")
        let intCap = max(1, maxIntDigits)
        if precision <= 0 {
            let intPart = normalized
                .split(separator: ".", maxSplits: 1, omittingEmptySubsequences: false)
                .first
                .map(String.init) ?? normalized
            return wholePart(intPart, intCap: intCap)
        }
        let allowed = normalized.filter { $0.isNumber || $0 == "." }
        guard let dotIndex = allowed.firstIndex(of: ".") else {
            return wholePart(allowed, intCap: intCap)
        }
        let head = wholePart(String(allowed[..<dotIndex]), intCap: intCap)
        let tail = String(allowed[allowed.index(after: dotIndex)...]).digitsOnly.prefix(precision)
        return head + "." + String(tail)
    }

    private static func wholePart(_ raw: String, intCap: Int) -> String {
        let digits = raw.digitsOnly
        let significant = digits.drop { $0 == "0" }
        guard !significant.isEmpty else { return String(digits.prefix(1)) }
        return String(significant.prefix(intCap))
    }
}
