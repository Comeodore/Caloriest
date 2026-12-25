import CaloriestStore
import os
import XCTest
@testable import Caloriest

@MainActor
class LocalStoreTestCase: BaseTestCase {

    static let server = "https://sync.caloriest.test"

    let uid = "the-local-store-has-one-account"

    private var folders: [URL] = []
    private var stores: [Store] = []
    private let keptToken = OSAllocatedUnfairLock<String?>(initialState: nil)

    override func setUp() {
        super.setUp()
        SyncScheduler.shared.stop()
        URLProtocolStub.reset()
    }

    override func tearDown() {
        stores.forEach { try? $0.close() }
        folders.forEach { try? FileManager.default.removeItem(at: $0) }
        stores = []
        folders = []
        URLProtocolStub.reset()
        super.tearDown()
    }

    var tokenInVault: String? {
        keptToken.withLock { $0 }
    }

    func tickingClock(from start: Date = Date(timeIntervalSince1970: 1_798_000_000)) -> @Sendable () -> Date {
        let ticks = OSAllocatedUnfairLock(initialState: 0)
        return {
            let passed = ticks.withLock { count in
                count += 1
                return count
            }
            return start.addingTimeInterval(Double(passed))
        }
    }

    func makeData(
        started: Bool = true,
        timeout: TimeInterval = 2,
        clock: (@Sendable () -> Date)? = nil
    ) async throws -> LocalData {
        let folder = FileManager.default.temporaryDirectory
            .appending(path: "CaloriestStoreTests-\(UUID().uuidString)", directoryHint: .isDirectory)
        folders.append(folder)
        let store = LocalData.openStore(in: folder, now: clock ?? { Date() })
        stores.append(store)
        if started {
            try await store.startWithoutServer(as: UUID())
        }
        let server = try XCTUnwrap(URL(string: Self.server))
        let transport = HTTPTransport(server: server, timeout: timeout, protocolClasses: [URLProtocolStub.self])
        let token = keptToken
        let vault = SessionVault(
            read: { token.withLock { $0 } },
            write: { new in token.withLock { $0 = new } }
        )
        return LocalData(store: store, transport: transport, vault: vault)
    }

    func relaunched(_ data: LocalData) throws -> LocalData {
        let folder = try XCTUnwrap(folders.last, "A store must be open before it can be opened again.")
        try data.store.close()
        let store = LocalData.openStore(in: folder)
        stores.append(store)
        return LocalData(store: store, transport: data.transport, vault: data.vault)
    }

    func first<Value: Sendable>(of stream: AsyncStream<Value>, within limit: Duration = .seconds(3)) async -> Value? {
        await withTaskGroup(of: Value?.self) { group in
            group.addTask {
                var iterator = stream.makeAsyncIterator()
                return await iterator.next()
            }
            group.addTask {
                try? await Task.sleep(for: limit)
                return nil
            }
            let value = await group.next() ?? nil
            group.cancelAll()
            return value
        }
    }

    func unwrapped<Value>(
        _ value: Value?,
        _ message: String = "",
        file: StaticString = #filePath,
        line: UInt = #line
    ) throws -> Value {
        try XCTUnwrap(value, message, file: file, line: line)
    }

    func entries(on day: String, in data: LocalData) async throws -> [DiaryEntry] {
        let day = try XCTUnwrap(CalendarDay(iso: day), "The test names a day that is not a calendar day: \(day)")
        return await data.value(.day(day))
    }
}

extension CartCommitItem {

    static func library(
        _ foodId: String,
        grams: Double,
        logged: CachedMacros,
        meal: Meal = .breakfast,
        day: String
    ) -> CartCommitItem {
        CartCommitItem(
            kind: .ownLibraryFood(foodId: foodId),
            meal: meal,
            day: day,
            grams: grams,
            cachedMacros: logged,
            per100g: grams > 0 ? logged.scaled(by: 100 / grams) : .zero,
            name: "",
            brand: nil,
            isLiquid: false,
            emoji: nil,
            imageURL: nil,
            defaultServingG: nil,
            packageG: nil
        )
    }

    static func remote(
        slug: String,
        barcode: String?,
        source: FoodSource = .zakaz,
        name: String,
        brand: String? = nil,
        per100g: CachedMacros,
        grams: Double,
        logged: CachedMacros,
        meal: Meal = .breakfast,
        day: String,
        imageURL: String? = nil
    ) -> CartCommitItem {
        CartCommitItem(
            kind: .remoteFood(slug: slug, barcode: barcode, source: source),
            meal: meal,
            day: day,
            grams: grams,
            cachedMacros: logged,
            per100g: per100g,
            name: name,
            brand: brand,
            isLiquid: false,
            emoji: nil,
            imageURL: imageURL,
            defaultServingG: nil,
            packageG: nil
        )
    }

    static func recipe(
        _ dishId: String,
        grams: Double,
        logged: CachedMacros,
        meal: Meal = .dinner,
        day: String
    ) -> CartCommitItem {
        CartCommitItem(
            kind: .dish(dishId: dishId),
            meal: meal,
            day: day,
            grams: grams,
            cachedMacros: logged,
            per100g: grams > 0 ? logged.scaled(by: 100 / grams) : .zero,
            name: "",
            brand: nil,
            isLiquid: false,
            emoji: nil,
            imageURL: nil,
            defaultServingG: nil,
            packageG: nil
        )
    }
}
