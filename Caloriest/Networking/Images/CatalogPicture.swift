import Foundation

nonisolated enum CatalogPicture {

    private static let pathPrefix = "/v1/image/"
    private static let endOfSegment = CharacterSet(charactersIn: "/\\?#%")
        .union(.whitespacesAndNewlines)
        .union(.controlCharacters)

    static func address(slug: String) -> String? {
        segment(slug).map { "https://\(FoodImageCachePolicy.proxyHost)\(pathPrefix)\($0)" }
    }

    static func slug(in imageURL: String?) -> String? {
        guard let text = imageURL?.trimmedNonEmpty, let url = URL(string: text), FoodImageCachePolicy.isProxyHosted(url),
              let path = url.path().removingPercentEncoding, path.hasPrefix(pathPrefix) else { return nil }
        return segment(String(path.dropFirst(pathPrefix.count)))
    }

    private static func segment(_ slug: String) -> String? {
        guard !["", ".", ".."].contains(slug), !slug.unicodeScalars.contains(where: endOfSegment.contains) else { return nil }
        return slug
    }
}
