import Foundation

@Observable
final nonisolated class ProfileGateViewModel {

    enum Stage: Equatable {
        case looking
        case noAnswer
        case unreadable
        case onboarding
        case diary
    }

    typealias ObserveUser = @Sendable (String) -> AsyncStream<UserAnswer>

    private(set) var stage: Stage = .looking
    private(set) var user: AppUser?

    private let observe: ObserveUser
    private let patience: Duration

    init(
        observe: @escaping ObserveUser = { ProfileRepository().observeUser(uid: $0) },
        patience: Duration = .seconds(4)
    ) {
        self.observe = observe
        self.patience = patience
    }

    @MainActor
    func start(uid: String) async {
        if user == nil { stage = .looking }
        let impatience = Task {
            try await Task.sleep(for: patience)
            if stage == .looking { stage = .noAnswer }
        }
        defer { impatience.cancel() }

        for await answer in observe(uid) {
            switch answer {
            case let .found(found):
                user = found
                stage = found.profileComplete ? .diary : .onboarding
            case .missing:
                user = nil
                stage = .onboarding
            case .unreadable where user == nil:
                stage = .unreadable
            case .unreadable:
                break
            }
        }
    }
}
