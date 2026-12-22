#if DEBUG
import FirebaseCore
@preconcurrency import FirebaseFirestore
import Foundation

nonisolated enum DemoMode {

    enum Scenario: String {
        case signedOut
        case new
        case full
        case over
        case reached
        case long
    }

    static let scenario: Scenario? = UserDefaults.standard.string(forKey: "demo").flatMap(Scenario.init(rawValue:))

    static var isActive: Bool {
        scenario != nil
    }

    static var clockOffset: TimeInterval {
        isActive ? UserDefaults.standard.double(forKey: "demoClockOffset") : 0
    }

    static var apiBaseURL: String? {
        isActive ? UserDefaults.standard.string(forKey: "demoAPI") ?? "http://127.0.0.1:8099" : nil
    }

    static var barcode: String? {
        isActive ? UserDefaults.standard.string(forKey: "demoBarcode") ?? "4820000000017" : nil
    }

    static var openedLink: URL? {
        isActive ? UserDefaults.standard.string(forKey: "demoLink").flatMap(URL.init(string:)) : nil
    }

    static var refusesWrites: Bool {
        isActive && UserDefaults.standard.bool(forKey: "demoRefuseWrites")
    }

    static var accountDeletion: AccountDeletion {
        let outcome = UserDefaults.standard.string(forKey: "demoDeletion")
        return AccountDeletion(
            checkConnection: { if outcome == "offline" { throw URLError(.notConnectedToInternet) } },
            confirmIdentity: {
                try await Task.sleep(for: .seconds(1))
                if outcome == "cancelled" { throw AccountDeletionError.cancelled }
            },
            eraseOnServer: { try await AccountClient().erase(bearer: "demo-token") },
            eraseFromPhone: {},
            removeSignIn: { if outcome == "unfinished" { throw URLError(.networkConnectionLost) } }
        )
    }

    static var profileAnswer: AsyncStream<UserAnswer>? {
        guard isActive else { return nil }
        return switch UserDefaults.standard.string(forKey: "demoProfile") {
        case "slow": AsyncStream { _ in }
        case "unreadable": AsyncStream { $0.yield(.unreadable) }
        default: nil
        }
    }

    static func startOver() {
        if let scenario {
            UserDefaults.standard.removeObject(forKey: seededKey(uid: uid(for: scenario)))
        }
        prepareFirestore()
    }

    static var initialAuthState: AuthState {
        switch scenario {
        case .none, .signedOut: .signedOut
        case let .some(scenario): .signedIn(uid: uid(for: scenario))
        }
    }

    static func signInState() -> AuthState {
        .signedIn(uid: "demo-new-\(UUID().uuidString.prefix(6))")
    }

    @discardableResult
    static func configureFirebase() -> Bool {
        guard let scenario else { return false }
        let options = FirebaseOptions(googleAppID: "1:1234567890:ios:0123456789abcdef", gcmSenderID: "1234567890")
        options.projectID = "demo-caloriest"
        options.apiKey = "AIzaSyDEMODEMODEMODEMODEMODEMODEMODEMO0"
        options.clientID = "demo.apps.googleusercontent.com"
        FirebaseApp.configure(options: options)
        prepareFirestore()
        let uid = uid(for: scenario)
        let seededKey = seededKey(uid: uid)
        if !UserDefaults.standard.bool(forKey: seededKey) {
            UserDefaults.standard.set(true, forKey: seededKey)
            DemoSeed.write(scenario, uid: uid, db: Firestore.firestore())
        }
        return true
    }

    static func prepareFirestore() {
        let db = Firestore.firestore()
        let settings = FirestoreSettings()
        settings.host = "127.0.0.1:9"
        settings.isSSLEnabled = false
        settings.cacheSettings = PersistentCacheSettings()
        db.settings = settings
        db.disableNetwork { _ in }
    }

    private static func seededKey(uid: String) -> String {
        "demoSeeded.\(uid)"
    }

    private static func uid(for scenario: Scenario) -> String {
        "demo-\(scenario.rawValue)"
    }
}
#endif
