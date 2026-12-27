#if DEBUG
import CaloriestStore
import Foundation
import os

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
        isActive ? UserDefaults.standard.string(forKey: "demoAPI") ?? "http://127.0.0.1:8099" : localServer
    }

    static var localServer: String? {
        guard let text = UserDefaults.standard.string(forKey: "server"), let host = URL(string: text)?.host(),
              ["127.0.0.1", "localhost", "::1"].contains(host) else { return nil }
        return text
    }

    static var contract: Int? {
        let asked = UserDefaults.standard.integer(forKey: "contract")
        return localServer != nil && asked > 0 ? asked : nil
    }

    static var trustedAppleSub: String? {
        localServer == nil ? nil : UserDefaults.standard.string(forKey: "appleSub")
    }

    static var barcode: String? {
        isActive ? UserDefaults.standard.string(forKey: "demoBarcode") ?? "4820000000017" : nil
    }

    static var openedLink: URL? {
        isActive || localServer != nil ? UserDefaults.standard.string(forKey: "demoLink").flatMap(URL.init(string:)) : nil
    }

    static var refusesWrites: Bool {
        isActive && UserDefaults.standard.bool(forKey: "demoRefuseWrites")
    }

    static var standstill: Standstill? {
        isActive ? UserDefaults.standard.string(forKey: "demoStandstill").flatMap(Standstill.init(rawValue:)) : nil
    }

    static var localData: LocalData? {
        if let scenario {
            return LocalData(
                store: LocalData.openStore(in: folder(named: "DemoStore-\(scenario.rawValue)")) {
                    pinnedStoreClock.withLock { $0 } ?? Date()
                },
                transport: LocalData.transport,
                vault: memoryVault
            )
        }
        guard localServer != nil else { return nil }
        return LocalData(
            store: LocalData.openStore(in: folder(named: "Store-local")),
            transport: LocalData.transport,
            vault: SessionVault.keychain(account: "token-local")
        )
    }

    static var initialAuthState: AuthState {
        switch scenario {
        case .none, .signedOut: .signedOut
        case .some: .signedIn(uid: accountId.uuidString)
        }
    }

    static func prepare() async {
        guard let scenario, scenario != .signedOut, !isSlow else { return }
        let store = LocalData.shared.store
        let isSeeded = UserDefaults.standard.bool(forKey: seededKey)
        guard !isSeeded || LocalData.shared.accountId == nil else { return }
        do {
            try await store.startWithoutServer(as: accountId)
            try await DemoSeed.write(scenario, into: store)
            UserDefaults.standard.set(true, forKey: seededKey)
        } catch {
            assertionFailure("The demo data could not be written: \(error)")
        }
    }

    static func pinStoreClock(to moment: Date?) {
        pinnedStoreClock.withLock { $0 = moment }
    }

    static func startOver() {
        UserDefaults.standard.removeObject(forKey: seededKey)
    }

    static func deleteAccount() async throws {
        try await Task.sleep(for: .seconds(1))
        switch UserDefaults.standard.string(forKey: "demoDeletion") {
        case "offline": throw AccountDeletionError.offline
        case "cancelled": throw AccountDeletionError.cancelled
        case "unfinished": throw AccountDeletionError.notDeleted
        default: break
        }
    }

    private static var isSlow: Bool {
        UserDefaults.standard.string(forKey: "demoProfile") == "slow"
    }

    private static let accountId = UUID(uuidString: "DE300000-0000-7000-8000-000000000001") ?? UUID()

    private static var seededKey: String {
        "demoSeeded.\(scenario?.rawValue ?? "")"
    }

    private static let pinnedStoreClock = OSAllocatedUnfairLock<Date?>(initialState: nil)

    private static let memoryVault: SessionVault = {
        let held = OSAllocatedUnfairLock<String?>(initialState: "demo-token")
        return SessionVault(read: { held.withLock { $0 } }, write: { token in held.withLock { $0 = token } })
    }()

    private static func folder(named name: String) -> URL {
        URL.applicationSupportDirectory.appending(path: name, directoryHint: .isDirectory)
    }
}
#endif
