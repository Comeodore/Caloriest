import CaloriestStore
import Foundation
import Network
import OSLog

nonisolated enum Standstill: String, Equatable {
    case appTooOld
    case copyRefused
    case serverBehind

    var message: String {
        switch self {
        case .appTooOld:
            String(localized: "Update Caloriest. This version can no longer save online. Your diary on this phone is kept.")
        case .copyRefused:
            String(localized: "Your diary could not be put back on the server. Nothing on this phone is lost.")
        case .serverBehind:
            String(localized: "The server is being repaired. Your changes are kept on this phone and will be sent later.")
        }
    }
}

@Observable
final nonisolated class SyncScheduler {
    private static let logger: Logger = .caloriest(.repositoryWrites)
    private static let retryEvery: Duration = .seconds(30)

    @MainActor static let shared = SyncScheduler()

    private(set) var standstill: Standstill? = SyncScheduler.rehearsedStandstill
    @ObservationIgnored private let data: @Sendable () -> LocalData
    @ObservationIgnored private let emojiWait: Duration
    @ObservationIgnored private var heartbeat: Task<Void, Never>?
    @ObservationIgnored private var network: NWPathMonitor?
    @ObservationIgnored private(set) var isOnline = true

    private static var rehearsedStandstill: Standstill? {
        #if DEBUG
        DemoMode.standstill
        #else
        nil
        #endif
    }

    init(data: @autoclosure @escaping @Sendable () -> LocalData = .shared, emojiWait: Duration = .seconds(8)) {
        self.data = data
        self.emojiWait = emojiWait
    }

    @MainActor
    var isRunning: Bool {
        heartbeat != nil
    }

    @MainActor
    func start() {
        guard heartbeat == nil else { return }
        standstill = nil
        beat(after: .zero)
        let monitor = NWPathMonitor()
        monitor.pathUpdateHandler = { path in
            let isOnline = path.status == .satisfied
            Task { @MainActor in SyncScheduler.shared.networkChanged(isOnline: isOnline) }
        }
        monitor.start(queue: .global(qos: .utility))
        network = monitor
    }

    @MainActor
    private func beat(after wait: Duration) {
        heartbeat?.cancel()
        heartbeat = Task { [weak self, data] in
            try? await Task.sleep(for: wait)
            if !Task.isCancelled, self?.isOnline == true {
                await self?.refresh()
            }
            while !Task.isCancelled {
                try? await Task.sleep(for: Self.retryEvery)
                guard !Task.isCancelled, await data().value(.unsentChanges) > 0 else { continue }
                await self?.send()
            }
        }
    }

    @MainActor
    func stop() {
        heartbeat?.cancel()
        heartbeat = nil
        network?.cancel()
        network = nil
        standstill = nil
    }

    @MainActor
    func changed(_ subject: WriteSubject) {
        #if DEBUG
        if DemoMode.refusesWrites {
            Task {
                try? await Task.sleep(for: .seconds(1.5))
                WriteFailureCenter.shared.report(subject)
            }
        }
        #endif
        guard isRunning else { return }
        Task { await send() }
    }

    @MainActor
    @discardableResult
    func send() async -> SyncReport? {
        await run { try await $0.sendChanges() }
    }

    @MainActor
    @discardableResult
    func refresh() async -> SyncReport? {
        await run { try await $0.refresh() }
    }

    @MainActor
    func networkChanged(isOnline: Bool) {
        let cameBack = isOnline && !self.isOnline
        self.isOnline = isOnline
        guard cameBack, isRunning else { return }
        Task { await refresh() }
    }

    @MainActor
    private func run(_ step: @Sendable (SyncClient) async throws -> SyncReport) async -> SyncReport? {
        guard isRunning else { return nil }
        do {
            let report = try await step(data().sync)
            guard isRunning else { return nil }
            receive(report)
            return report
        } catch {
            Self.logger.error("[Sync] run failed: \(String(describing: error), privacy: .public)")
            return nil
        }
    }

    @MainActor
    func receive(_ report: SyncReport) {
        for subject in report.undone {
            Self.logger.notice("[Sync] a change was undone subject=\(subject.rawValue, privacy: .public)")
            WriteFailureCenter.shared.report(WriteSubject(subject))
        }
        if report.expectsEmoji, isRunning {
            beat(after: emojiWait)
        }
        switch report.stop {
        case .finished, .unavailable:
            break
        case .signInNeeded:
            SessionEvents.report(.endedByServer)
        case .accountDeleted:
            SessionEvents.report(.accountGone)
        case let .appTooOld(oldest):
            Self.logger.error("[Sync] the server wants a newer app oldest=\(oldest ?? -1, privacy: .public)")
            standstill = .appTooOld
        case let .copyRefused(reason):
            Self.logger.error("[Sync] the whole copy was refused reason=\(reason, privacy: .public)")
            standstill = .copyRefused
        case .serverBehind:
            Self.logger.error("[Sync] the server is behind this phone")
            standstill = .serverBehind
        }
    }
}
