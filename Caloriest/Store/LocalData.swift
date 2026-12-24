import CaloriestStore
import Foundation
import OSLog

nonisolated struct LocalData {
    private static let logger: Logger = .caloriest(.repositoryWrites)

    static let shared = LocalData.open()

    let store: Store
    let transport: HTTPTransport
    let sync: SyncClient
    let vault: SessionVault

    init(store: Store, transport: HTTPTransport, vault: SessionVault) {
        self.store = store
        self.transport = transport
        self.vault = vault
        sync = SyncClient(store: store, transport: transport, token: vault.token)
    }

    var accountId: UUID? {
        (try? store.readNow(.syncState()))?.userId
    }

    @discardableResult
    func write<Value: Sendable>(
        _ subject: WriteSubject,
        _ action: @Sendable (Store) async throws -> Value
    ) async throws -> Value {
        let value = try await action(store)
        Task { @MainActor in SyncScheduler.shared.changed(subject) }
        return value
    }

    private static func open() -> LocalData {
        #if DEBUG
        if let demo = DemoMode.localData { return demo }
        #endif
        return LocalData(store: openStore(in: folder), transport: transport, vault: .keychain)
    }

    static var transport: HTTPTransport {
        let server = URL(string: ProxyAPI.baseURL) ?? URL(fileURLWithPath: "/")
        #if DEBUG
        if let contract = DemoMode.contract { return HTTPTransport(server: server, contract: contract) }
        #endif
        return HTTPTransport(server: server)
    }

    private static var folder: URL {
        URL.applicationSupportDirectory.appending(path: "Store", directoryHint: .isDirectory)
    }

    static func openStore(in folder: URL, now: @escaping @Sendable () -> Date = { Date() }) -> Store {
        do {
            return try Store(directory: folder, now: now)
        } catch {
            logger.fault("[Store] open failed, the folder is set aside: \(String(describing: error), privacy: .public)")
        }
        let aside = folder.deletingLastPathComponent()
            .appending(path: "Store-unreadable-\(Int(Date().timeIntervalSince1970))", directoryHint: .isDirectory)
        try? FileManager.default.moveItem(at: folder, to: aside)
        do {
            return try Store(directory: folder, now: now)
        } catch {
            fatalError("The diary database cannot be opened: \(error)")
        }
    }
}
