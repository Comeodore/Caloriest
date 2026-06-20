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
            return String(intPart.digitsOnly.prefix(intCap))
        }
        let allowed = normalized.filter { $0.isNumber || $0 == "." }
        guard let dotIndex = allowed.firstIndex(of: ".") else {
            return String(allowed.digitsOnly.prefix(intCap))
        }
        let head = String(allowed[..<dotIndex]).digitsOnly.prefix(intCap)
        let tail = String(allowed[allowed.index(after: dotIndex)...]).digitsOnly.prefix(precision)
        return String(head) + "." + String(tail)
    }
}
