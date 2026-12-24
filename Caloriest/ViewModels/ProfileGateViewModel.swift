import Foundation

@Observable
final nonisolated class ProfileGateViewModel {
    enum Stage: Equatable {
        case looking
        case noAnswer
        case onboarding
        case diary
    }

    typealias ObserveProfile = @Sendable () -> AsyncStream<ProfileAnswer>

    private(set) var stage: Stage = .looking

    private let observe: ObserveProfile
    private let patience: Duration

    init(
        observe: @escaping ObserveProfile = { ProfileRepository().observeProfile() },
        patience: Duration = .seconds(4)
    ) {
        self.observe = observe
        self.patience = patience
    }

    @MainActor
    func start() async {
        if stage != .diary, stage != .onboarding { stage = .looking }
        let impatience = Task {
            try await Task.sleep(for: patience)
            if stage == .looking { stage = .noAnswer }
        }
        defer { impatience.cancel() }
        for await answer in observe() {
            switch answer {
            case .found:
                stage = .diary
            case .missing:
                stage = .onboarding
            case .notDownloadedYet where stage == .diary || stage == .onboarding:
                stage = .looking
            case .notDownloadedYet:
                break
            }
        }
    }
}
