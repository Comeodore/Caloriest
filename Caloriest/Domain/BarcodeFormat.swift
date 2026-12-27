import Foundation

nonisolated enum BarcodeFormat {

    private static let lookupLength = 1...64
    private static let lookupCharacters = CharacterSet(
        charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-"
    )

    static func gtin14(_ raw: String) -> String {
        let code = raw.trimmed
        guard code.wholeMatch(of: #/[0-9]{1,14}/#) != nil else { return code }
        return String(repeating: "0", count: 14 - code.count) + code
    }

    static func canBeLookedUp(_ code: String) -> Bool {
        lookupLength.contains(code.count) && code.unicodeScalars.allSatisfy(lookupCharacters.contains)
    }
}
