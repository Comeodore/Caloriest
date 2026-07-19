import Foundation

nonisolated enum BarcodeFormat {

    static func gtin14(_ raw: String) -> String {
        let code = raw.trimmed
        guard code.wholeMatch(of: #/[0-9]{1,14}/#) != nil else { return code }
        return String(repeating: "0", count: 14 - code.count) + code
    }
}
