import Foundation

nonisolated enum RecipeImageURL {

    static let pathPrefix = "/v1/recipe-image/"

    private static let idLengthRange = 1...64

    static func id(from urlString: String?) -> String? {
        guard let cleaned = urlString?.trimmedNonEmpty, let url = URL(string: cleaned) else { return nil }
        return validatedId(in: url)
    }

    static func isUserPhoto(_ url: URL) -> Bool {
        validatedId(in: url) != nil
    }

    static func path(id: String) -> String? {
        validated(id).map { pathPrefix + $0 }
    }

    static func canonical(id: String) -> String? {
        path(id: id).map { "https://\(FoodImageCachePolicy.proxyHost)\($0)" }
    }

    private static func validatedId(in url: URL) -> String? {
        guard url.scheme?.lowercased() == "https" else { return nil }
        guard url.host()?.lowercased() == FoodImageCachePolicy.proxyHost else { return nil }
        guard url.port == nil || url.port == 443 else { return nil }
        let path = url.path()
        guard path.hasPrefix(pathPrefix) else { return nil }
        return validated(String(path.dropFirst(pathPrefix.count)))
    }

    private static func validated(_ id: String) -> String? {
        ServerIssuedId.validated(rawSegment: id, length: idLengthRange)
    }
}
