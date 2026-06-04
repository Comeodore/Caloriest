import CaloriestShared
import OSLog
import SwiftUI

struct SignedInGate: View {

    private static let logger: Logger = .caloriest(.appLifecycle)

    let uid: String

    @Environment(AuthCoordinator.self) private var auth
    @Environment(LaunchCoordinator.self) private var launch
    @State private var profileComplete: Bool?
    @State private var diaryDeletionCoordinator = DiaryDeletionCoordinator()

    var body: some View {
        Group {
            switch profileComplete {
            case .some(true):
                MainTabView(uid: uid)
            case .some(false):
                OnboardingFlowView(uid: uid) { profileComplete = true }
                    .onAppear { launch.markReady(.onboarding) }
            case .none:
                SignedInGatePlaceholder()
            }
        }
        .environment(diaryDeletionCoordinator)
        .transition(.opacity)
        .animation(AppMotion.standard(duration: AppMotion.Duration.onbFwd), value: profileComplete)
        .task(id: uid) {
            if UITestEnvironment.isRunningUITests {
                let next = UITestEnvironment.mockProfileComplete ?? false
                Self.logger.info("[App] SignedInGate test-mode profileComplete=\(next, privacy: .public) uid=\(uid, privacy: .private)")
                profileComplete = next
                return
            }
            Self.logger.info("[App] SignedInGate.task attach observeUser uid=\(uid, privacy: .private)")
            let repo = ProfileRepository()
            for await user in repo.observeUser(uid: uid) {
                guard !auth.isDeletingAccount else {
                    Self.logger.debug("[App] SignedInGate.consume suppressed (deleteAccount in flight) uid=\(uid, privacy: .private)")
                    continue
                }
                let next = user?.profileComplete ?? false
                if profileComplete != next {
                    Self.logger.info("[App] SignedInGate.consume uid=\(uid, privacy: .private) profileComplete=\(next, privacy: .public)")
                    profileComplete = next
                }
            }
            Self.logger.info("[App] SignedInGate.task detach observeUser uid=\(uid, privacy: .private)")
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
