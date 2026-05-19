import OSLog
import SwiftUI

struct SignedInGate: View {

    let uid: String

    @State private var profileComplete: Bool?

    private static let logger = Logger(subsystem: "com.caloriest.app", category: "App.Lifecycle")

    var body: some View {
        Group {
            switch profileComplete {
            case .some(true):
                MainTabView(uid: uid)
            case .some(false):
                OnboardingFlowView(uid: uid)
            case .none:
                SignedInGatePlaceholder()
            }
        }
        .transition(.opacity.combined(with: .scale(scale: 0.98)))
        .animation(AppMotion.smooth(duration: AppMotion.Duration.authRoute), value: profileComplete)
        .task(id: uid) {
            Self.logger.info("SignedInGate.task attach observeUser uid=\(uid, privacy: .private)")
            let repo = ProfileRepository()
            for await user in repo.observeUser(uid: uid) {
                let next = user?.profileComplete ?? false
                if profileComplete != next {
                    Self.logger.info("SignedInGate.consume uid=\(uid, privacy: .private) profileComplete=\(next, privacy: .public)")
                    profileComplete = next
                }
            }
            Self.logger.info("SignedInGate.task detach observeUser uid=\(uid, privacy: .private)")
        }
    }
}

private struct SignedInGatePlaceholder: View {

    @State private var showsSpinner: Bool = false

    var body: some View {
        ZStack {
            AppColor.bgBase
                .ignoresSafeArea()

            if showsSpinner {
                ProgressView()
                    .controlSize(.regular)
                    .tint(AppColor.Onb.textSec)
                    .transition(.opacity)
            }
        }
        .animation(AppMotion.ease(duration: AppMotion.Duration.onbFwd), value: showsSpinner)
        .task {
            try? await Task.sleep(for: .milliseconds(250))
            showsSpinner = true
        }
    }
}
