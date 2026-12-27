import CaloriestStore
import XCTest
@testable import Caloriest

enum SnapshotDiary {
    case full
    case long
    case emptyToday

    private static var written: (diary: SnapshotDiary, changes: Int)?

    private var scenario: DemoMode.Scenario {
        switch self {
        case .full, .emptyToday: .full
        case .long: .long
        }
    }

    private var lastLoggedDay: Date {
        self == .emptyToday ? SnapshotDefaults.now.addingTimeInterval(-86_400) : SnapshotDefaults.now
    }

    func write() async throws {
        let store = LocalData.shared.store
        if let written = Self.written, written.diary == self, await written.changes == Self.changesInStore() { return }
        Self.written = nil
        let account = try XCTUnwrap(UUID(uuidString: Self.uid))
        SnapshotDefaults.setClock(to: lastLoggedDay)
        defer { SnapshotDefaults.setClock(to: SnapshotDefaults.now) }
        try await store.startWithoutServer(as: account)
        try await DemoSeed.write(scenario, into: store)
        Self.written = await (self, Self.changesInStore())
    }

    static var uid: String {
        if case let .signedIn(uid) = DemoMode.initialAuthState { return uid }
        return ""
    }

    static var isWrittenByTheApp: Bool {
        UserDefaults.standard.bool(forKey: "demoSeeded.\(DemoMode.scenario?.rawValue ?? "")") && LocalData.shared.accountId != nil
    }

    private static func changesInStore() async -> Int {
        await LocalData.shared.value(.unsentChanges)
    }
}
