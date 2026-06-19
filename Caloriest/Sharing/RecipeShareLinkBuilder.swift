import Foundation

nonisolated enum RecipeShareLinkBuilder {

    static let scheme = "https"
    static let host = "caloriest-api.comeodore.services"
    static let pathPrefix = "r"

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
        let components = url.pathComponents.filter { $0 != "/" }
        guard components.count == 2, components[0] == pathPrefix else { return nil }
        let token = components[1]
        guard !token.isEmpty else { return nil }
        return token
    }
}
