import Foundation

nonisolated enum RecipeShareLinkBuilder {

    static let scheme = "caloriest"
    static let importHost = "import"
    static let payloadQueryKey = "d"

    static func customSchemeURL(for dishes: [Dish]) throws -> URL {
        let payload = try RecipeShareCodec.encode(dishes)
        var components = URLComponents()
        components.scheme = scheme
        components.host = importHost
        components.queryItems = [URLQueryItem(name: payloadQueryKey, value: payload)]
        guard let url = components.url else { throw RecipeShareError.malformed }
        return url
    }

    static func payloadData(for dishes: [Dish]) throws -> Data {
        let payload = try RecipeShareCodec.encode(dishes)
        guard let data = payload.data(using: .utf8) else { throw RecipeShareError.malformed }
        return data
    }

    static func decode(data: Data) throws -> [Dish] {
        guard let string = String(data: data, encoding: .utf8) else { throw RecipeShareError.malformed }
        return try RecipeShareCodec.decode(string)
    }

    static func parseImportURL(_ url: URL) -> String? {
        guard url.scheme?.lowercased() == scheme else { return nil }
        guard url.host?.lowercased() == importHost else { return nil }
        guard let components = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return nil }
        return components.queryItems?.first { $0.name == payloadQueryKey }?.value
    }
}
