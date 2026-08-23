import Foundation

nonisolated enum RecipeImageURL {

    static let pathPrefix = "/v1/recipe-image/"

    private static let idLengthRange = 1...64
    private static let allowedIdCharacters = CharacterSet(
        charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789_-"
    )

    static func id(from urlString: String?) -> String? {
        guard let cleaned = urlString?.trimmedNonEmpty, let url = URL(string: cleaned) else { return nil }
        return validatedId(in: url)
    }

    static func sanitized(_ urlString: String?) -> String? {
        guard let cleaned = urlString?.trimmedNonEmpty, let url = URL(string: cleaned) else { return nil }
        guard let id = validatedId(in: url) else { return nil }
        return canonical(id: id)
    }

    static func isUserPhoto(_ url: URL) -> Bool {
        validatedId(in: url) != nil
    }

    private static func canonical(id: String) -> String {
        "https://\(FoodImageCachePolicy.proxyHost)\(pathPrefix)\(id)"
    }

    private static func validatedId(in url: URL) -> String? {
        guard url.scheme?.lowercased() == "https" else { return nil }
        guard url.host()?.lowercased() == FoodImageCachePolicy.proxyHost else { return nil }
        guard url.port == nil || url.port == 443 else { return nil }
        let path = url.path()
        guard path.hasPrefix(pathPrefix) else { return nil }
        let segment = String(path.dropFirst(pathPrefix.count))
        guard let decoded = segment.removingPercentEncoding, decoded == segment else { return nil }
        guard idLengthRange.contains(decoded.count) else { return nil }
        guard decoded.unicodeScalars.allSatisfy(allowedIdCharacters.contains) else { return nil }
        return decoded
    }
}
