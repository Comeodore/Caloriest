import Foundation

nonisolated enum ServerIssuedId {

    private static let allowedCharacters = CharacterSet(
        charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789_-"
    )

    static func validated(rawSegment segment: String, length: ClosedRange<Int>) -> String? {
        guard let decoded = segment.removingPercentEncoding, decoded == segment else { return nil }
        guard length.contains(decoded.count) else { return nil }
        guard decoded.unicodeScalars.allSatisfy(allowedCharacters.contains) else { return nil }
        return decoded
    }
}
