import Foundation

public nonisolated enum SyncStop: Equatable, Sendable {
    case finished
    case unavailable
    case serverBehind
    case copyRefused(reason: String)
    case signInNeeded
    case accountDeleted
    case appTooOld(oldest: Int?)
}

public nonisolated enum AccountDeletion: Equatable, Sendable {
    case deleted
    case cancelled
    case anotherPerson
    case signInNeeded
    case notDeleted
}

public nonisolated struct SyncReport: Equatable, Sendable {
    public var stop: SyncStop
    public var undone: [ChangeSubject]
    public var expectsEmoji: Bool

    public init(stop: SyncStop, undone: [ChangeSubject] = [], expectsEmoji: Bool = false) {
        self.stop = stop
        self.undone = undone
        self.expectsEmoji = expectsEmoji
    }
}

public actor SyncClient {

    private enum Step {
        case send
        case download
        case giveBack
    }

    private static let mostDetoursInARun = 12
    private static let mostProofsForADeletion = 3

    private let store: Store
    private let transport: any SyncTransport
    private var token: String?
    private var last: Task<SyncReport, Error>?
    private var step = Step.send
    private var nextEpoch: String?
    private var undone: [ChangeSubject] = []
    private var expectsEmoji = false
    private var standstill: SyncStop?

    public init(store: Store, transport: any SyncTransport, token: String?) {
        self.store = store
        self.transport = transport
        self.token = token
    }

    @discardableResult
    public func use(_ session: Session, appleSub: String) async throws -> SignInOutcome {
        _ = await last?.result
        step = .send
        nextEpoch = nil
        standstill = nil
        let outcome = try await store.use(session, appleSub: appleSub)
        token = outcome == .ready ? session.token : nil
        return outcome
    }

    @discardableResult
    public func sendChanges() async throws -> SyncReport {
        try await enqueueRun(refreshing: false)
    }

    @discardableResult
    public func refresh() async throws -> SyncReport {
        try await enqueueRun(refreshing: true)
    }

    public func deleteAccount(
        over accounts: any AccountTransport,
        proving askApple: @Sendable () async -> (any IdentityProof)?
    ) async throws -> AccountDeletion {
        _ = await last?.result
        guard let token else { return .signInNeeded }
        for _ in 0..<Self.mostProofsForADeletion {
            switch await accounts.deleteAccount(token: token) {
            case .deleted: return try await accountIsGone()
            case .sessionEnded: return endSession()
            case .unavailable: return .notDeleted
            case .confirmFirst: break
            }
            guard let proof = await askApple() else { return .cancelled }
            switch await accounts.confirm(proof, token: token) {
            case .confirmed, .appleRefused: break
            case .anotherPerson: return .anotherPerson
            case .sessionEnded: return endSession()
            case .accountDeleted: return try await accountIsGone()
            case .unavailable: return .notDeleted
            }
        }
        return .notDeleted
    }

    public func forget(erasingCopy: Bool) async throws {
        token = nil
        step = .send
        nextEpoch = nil
        standstill = nil
        if erasingCopy { try await store.eraseCopy() }
    }

    private func endSession() -> AccountDeletion {
        token = nil
        return .signInNeeded
    }

    private func accountIsGone() async throws -> AccountDeletion {
        try await forgetAccount()
        return .deleted
    }

    private func forgetAccount() async throws {
        try await forget(erasingCopy: true)
    }

    private func enqueueRun(refreshing: Bool) async throws -> SyncReport {
        let previous = last
        let run = Task {
            _ = await previous?.result
            return try await self.run(refreshing: refreshing)
        }
        last = run
        return try await run.value
    }

    private func run(refreshing: Bool) async throws -> SyncReport {
        undone = []
        expectsEmoji = false
        if let standstill { return report(standstill) }
        var isFresh = !refreshing
        var detours = 0
        while detours < Self.mostDetoursInARun {
            let (state, head) = try await store.nextStep()
            guard let token, let state, Session.user(in: token) == state.userId else { return report(.signInNeeded) }
            if step == .send, head == nil, isFresh, state.epoch != nil, !state.isOutdated { return report(.finished) }

            let request = try await request(state, head)
            let answer = await transport.answer(to: request, token: token)
            guard self.token == token else { return report(.unavailable) }
            if let stop = try await receive(answer, to: request, state, head) {
                if stop.lastsUntilTheNextStart { standstill = stop }
                return report(stop)
            }
            switch answer {
            case let .applied(revision) where revision <= (state.knownRevision ?? 0) + 1: break
            case .copy, .unchanged: isFresh = true
            default: detours += 1
            }
        }
        return report(.unavailable)
    }

    private func report(_ stop: SyncStop) -> SyncReport {
        SyncReport(stop: stop, undone: undone, expectsEmoji: expectsEmoji)
    }

    private func request(_ state: SyncState, _ head: PendingChange?) async throws -> SyncRequest {
        switch step {
        case .giveBack:
            return try await .giveBack(store.rowsWithoutQueue(), epoch: nextEpoch ?? "", lineage: state.wholeLineage)
        case .download:
            return .download(epoch: nextEpoch ?? state.epoch, knownRevision: nextEpoch == nil && !state.isOutdated ? state.knownRevision : nil)
        case .send:
            if state.isOutdated { return .download(epoch: state.epoch, knownRevision: nil) }
            guard let head, let epoch = state.epoch, let known = state.knownRevision else {
                return .download(epoch: state.epoch, knownRevision: state.knownRevision)
            }
            return try .change(head, epoch: epoch, baseRevision: known)
        }
    }

    private func receive(
        _ answer: SyncAnswer,
        to request: SyncRequest,
        _ state: SyncState,
        _ head: PendingChange?
    ) async throws -> SyncStop? {
        switch answer {
        case let .applied(revision):
            guard let head, let known = state.knownRevision else { return .unavailable }
            try await accepted(head, at: revision, known: known)
            expectsEmoji = expectsEmoji || head.leavesAnEmojiToTheServer
        case let .copy(copy):
            try await undone += store.replaceQueue(over: copy)
            step = .send
            nextEpoch = nil
        case .unchanged:
            step = .send
        case .stale:
            step = .download
            nextEpoch = nil
        case let .epochChanged(epoch, restoredFrom):
            step = state.isAhead(ofRestored: restoredFrom) ? .giveBack : .download
            nextEpoch = epoch
        case .replaceNotAllowed:
            step = .download
        case let .refused(reason):
            guard case .change = request, let head else { return .copyRefused(reason: reason) }
            try await refused(head, reason: reason)
        case .serverBehind:
            return .serverBehind
        case .sessionEnded:
            token = nil
            return .signInNeeded
        case .accountDeleted:
            try await forgetAccount()
            return .accountDeleted
        case let .appTooOld(oldest):
            return .appTooOld(oldest: oldest)
        case .unavailable:
            return .unavailable
        }
        return nil
    }

    private func accepted(_ head: PendingChange, at revision: Int, known: Int) async throws {
        if revision == known + 1 {
            try await store.accept(head.id, at: revision)
        } else if revision <= known {
            try await undone += store.takeOut(head.id, revivingRemovedRows: true)
        } else {
            step = .download
            nextEpoch = nil
        }
    }

    private func refused(_ head: PendingChange, reason: String) async throws {
        if reason == "recipes_photo_fkey", head.showsPhoto {
            try await undone += store.forgetPhoto(of: head)
        } else {
            undone.append(head.subject)
            try await undone += store.takeOut(head.id, revivingRemovedRows: false)
        }
    }
}

private nonisolated extension SyncStop {

    var lastsUntilTheNextStart: Bool {
        switch self {
        case .serverBehind, .copyRefused, .appTooOld: true
        case .finished, .unavailable, .signInNeeded, .accountDeleted: false
        }
    }
}

private nonisolated extension PendingChange {

    var showsPhoto: Bool {
        ((change.inserts[.recipes] ?? []) + (change.updates[.recipes] ?? [])).contains { $0["photoId"]?.text != nil }
    }

    var leavesAnEmojiToTheServer: Bool {
        let withoutPicture = (change.inserts[.foods] ?? []).contains { product in
            product["emoji"]?.text == nil && product["hasImage"] != .bool(true)
        }
        let renamed = ((change.updates[.recipes] ?? []) + (change.updates[.foods] ?? [])).contains { row in
            ["name", "brand", "ingredients"].contains { row[$0] != nil }
        }
        return change.inserts[.recipes]?.isEmpty == false || withoutPicture || renamed
    }
}
