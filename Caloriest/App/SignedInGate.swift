import CaloriestShared
import OSLog
import SwiftUI

struct SignedInGate: View {

    private static let logger: Logger = .caloriest(.appLifecycle)

    let uid: String

    @Environment(AuthCoordinator.self) private var auth
    @Environment(LaunchCoordinator.self) private var launch
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var profileComplete: Bool?
    @State private var usesGateSplash: Bool?
    @State private var diaryLoaded: Bool = false
    @State private var freshlyOnboarded: Bool = false
    @State private var revealed: Bool = false
    @State private var diaryDeletionCoordinator = DiaryDeletionCoordinator()

    private var splashMotionDisabled: Bool {
        reduceMotion || UITestEnvironment.shouldDisableAnimations || launch.isFirstLaunchOfBuild
    }

    private var splashVisible: Bool {
        (usesGateSplash ?? false) && !revealed
    }

    private var splashReady: Bool {
        switch profileComplete {
        case .none: false
        case .some(false): true
        case .some(true): diaryLoaded
        }
    }

    var body: some View {
        ZStack {
            resolvedContent

            if splashVisible {
                LaunchSplash(
                    ready: splashReady,
                    motionDisabled: splashMotionDisabled,
                    logContext: "gate",
                    onFinished: handleSplashFinished
                )
                .transition(.opacity)
                .zIndex(1)
            }
        }
        .environment(diaryDeletionCoordinator)
        .animation(AppMotion.standard(duration: AppMotion.Duration.onbFwd), value: revealed)
        .onAppear(perform: handleAppear)
        .task(id: uid) { await observeProfile() }
    }

    @ViewBuilder private var resolvedContent: some View {
        switch profileComplete {
        case .none:
            OnbBackground()
                .ignoresSafeArea()
        case .some(true):
            MainTabView(
                uid: uid,
                freshlyOnboarded: freshlyOnboarded,
                onDiaryReady: handleDiaryReady
            )
        case .some(false):
            OnboardingFlowView(uid: uid, onFinished: handleOnboardingFinished)
                .onAppear { launch.markReady(.onboarding) }
        }
    }

    private func handleAppear() {
        guard usesGateSplash == nil else { return }
        let uses = launch.overlayDismissed
        usesGateSplash = uses
        Self.logger
            .info(
                "[App] SignedInGate.appear usesGateSplash=\(uses, privacy: .public) (overlayDismissed=\(launch.overlayDismissed, privacy: .public)) uid=\(uid, privacy: .private)"
            )
    }

    private func observeProfile() async {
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

    private func handleDiaryReady() {
        guard !diaryLoaded else { return }
        Self.logger.info("[App] SignedInGate.diaryReady — gate splash may finish uid=\(uid, privacy: .private)")
        diaryLoaded = true
    }

    private func handleOnboardingFinished() {
        Self.logger.info("[App] SignedInGate.onboardingFinished — empty Calories shown immediately uid=\(uid, privacy: .private)")
        freshlyOnboarded = true
        profileComplete = true
    }

    private func handleSplashFinished() {
        guard !revealed else { return }
        Self.logger.info("[App] SignedInGate gate splash finished — revealing content uid=\(uid, privacy: .private)")
        revealed = true
    }
}
