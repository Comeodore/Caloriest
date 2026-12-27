import Foundation

nonisolated enum RecipeShareLinkBuilder {

    static let scheme = "https"
    static let host = "caloriest-api.comeodore.services"
    static let pathPrefix = "r"

    private static let tokenLengthRange = 1...64

    static func universalLink(token: String) -> URL? {
        var components = URLComponents()
        components.scheme = scheme
        components.host = host
        components.path = "/\(pathPrefix)/\(token)"
        return components.url
    }

    static func parseImportToken(_ url: URL) -> String? {
        guard url.scheme?.lowercased() == scheme else { return nil }
        guard url.host?.lowercased() == host else { return nil }
        let segments = url.path().split(separator: "/").map(String.init)
        guard segments.count == 2, segments[0] == pathPrefix else { return nil }
        return ServerIssuedId.validated(rawSegment: segments[1], length: tokenLengthRange)
    }
}
