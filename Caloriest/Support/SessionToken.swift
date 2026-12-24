import Foundation

nonisolated enum SessionToken {
    static func current() async throws -> String? {
        #if DEBUG
        if DemoMode.isActive { return "demo-token" }
        #endif
        return LocalData.shared.vault.token
    }
}
