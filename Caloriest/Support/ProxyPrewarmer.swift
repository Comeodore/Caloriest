@preconcurrency import FirebaseAuth
import Foundation

enum ProxyPrewarmer {

    static func prewarm() async {
        async let proxy: Void = ProxyAPI.prewarm()
        async let token: Void = warmIdToken()

        _ = await (proxy, token)
    }

    private static func warmIdToken() async {
        guard let user = Auth.auth().currentUser else { return }
        _ = try? await user.getIDToken()
    }
}
