import Foundation

nonisolated extension NSError {
    func matchesDomainAndCode(_ other: NSError) -> Bool {
        domain == other.domain && code == other.code
    }
}
