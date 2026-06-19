@preconcurrency import FirebaseAuth
import Foundation
import OSLog

enum ProxyPrewarmer {

    private static let logger: Logger = .caloriest(.appLifecycle)

    static func prewarm() async {
        guard !RepositoryFactory.isUITestBypassActive else {
            logger.info("[App] ProxyPrewarmer skipped — UI-test bypass active")
            return
        }

        logger.info("[App] ProxyPrewarmer start")

        async let proxy: Void = ProxyAPI.prewarm()
        async let token: Void = warmIdToken()

        _ = await (proxy, token)

        logger.info("[App] ProxyPrewarmer done")
    }

    private static func warmIdToken() async {
        guard let user = Auth.auth().currentUser else { return }
        do {
            _ = try await user.getIDToken()
            logger.info("[App] ProxyPrewarmer ID token warmed")
        } catch {
            logger.debug("[App] ProxyPrewarmer ID token warm failed: \(error.localizedDescription, privacy: .public)")
        }
    }
}
