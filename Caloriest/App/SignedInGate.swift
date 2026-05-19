import SwiftUI
import OSLog

@Observable
nonisolated final class SignedInGateModel {

    var profileComplete: Bool?

    private static let logger = Logger(subsystem: "com.caloriest.app", category: "App.Lifecycle")

    func consume(user: AppUser?, uid: String) {
        let next = user?.profileComplete ?? false
        if profileComplete != next {
            Self.logger.info("SignedInGate.consume uid=\(uid, privacy: .private) profileComplete=\(next, privacy: .public)")
        }
        profileComplete = next
    }
}

struct SignedInGate: View {

    let uid: String

    @State private var model = SignedInGateModel()

    private static let logger = Logger(subsystem: "com.caloriest.app", category: "App.Lifecycle")

    var body: some View {
        Group {
            switch model.profileComplete {
            case .none:
                AppColor.bgBase
                    .ignoresSafeArea()
            case .some(false):
                OnboardingFlowView(uid: uid)
            case .some(true):
                MainTabView(uid: uid)
            }
        }
        .task(id: uid) {
            Self.logger.info("SignedInGate.task attach observeUser uid=\(uid, privacy: .private)")
            let repo = ProfileRepository()
            for await user in repo.observeUser(uid: uid) {
                model.consume(user: user, uid: uid)
            }
            Self.logger.info("SignedInGate.task detach observeUser uid=\(uid, privacy: .private)")
        }
    }
}
