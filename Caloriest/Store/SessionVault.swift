import Foundation
import OSLog
import Security

nonisolated struct SessionVault {
    private static let logger: Logger = .caloriest(.auth)
    private static let service = "com.caloriest.session"
    static let keychain = keychain(account: "token")

    static func keychain(account: String) -> SessionVault {
        SessionVault(
            read: { readFromKeychain(account) },
            write: { writeToKeychain($0, account) }
        )
    }

    let read: @Sendable () -> String?
    let write: @Sendable (String?) -> Void

    var token: String? {
        read()
    }

    func keep(_ token: String) {
        write(token)
    }

    func clear() {
        write(nil)
    }

    private static func query(_ account: String) -> [CFString: Any] {
        [
            kSecClass: kSecClassGenericPassword,
            kSecAttrService: service,
            kSecAttrAccount: account
        ]
    }

    private static func readFromKeychain(_ account: String) -> String? {
        var found: CFTypeRef?
        let status = SecItemCopyMatching(
            query(account).merging([kSecReturnData: true, kSecMatchLimit: kSecMatchLimitOne]) { $1 } as CFDictionary,
            &found
        )
        guard status == errSecSuccess, let data = found as? Data else {
            if status != errSecItemNotFound {
                logger.error("[Auth] session read failed status=\(status, privacy: .public)")
            }
            return nil
        }
        return String(data: data, encoding: .utf8)
    }

    private static func writeToKeychain(_ token: String?, _ account: String) {
        SecItemDelete(query(account) as CFDictionary)
        guard let token else { return }
        let status = SecItemAdd(
            query(account).merging([
                kSecValueData: Data(token.utf8),
                kSecAttrAccessible: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
            ]) { $1 } as CFDictionary,
            nil
        )
        if status != errSecSuccess {
            logger.error("[Auth] session save failed status=\(status, privacy: .public)")
        }
    }
}
