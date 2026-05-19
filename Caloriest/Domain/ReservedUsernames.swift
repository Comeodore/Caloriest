import Foundation

nonisolated enum ReservedUsernames {

    static let set: Set<String> = [
        "admin", "support", "help", "caloriest", "me",
        "system", "team", "root", "owner", "official",
        "staff", "about", "privacy", "terms", "app",
        "api", "www", "mail", "contact", "info",
        "security", "test", "null", "undefined", "true",
        "false", "moderator", "bot", "service",
        "anonymous", "deleted", "owner_"
    ]

    static func contains(_ candidate: String) -> Bool {
        set.contains(candidate.lowercased())
    }
}
