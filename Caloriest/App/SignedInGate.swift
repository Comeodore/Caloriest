import SwiftUI

struct SignedInGate: View {

    let uid: String

    @Environment(AuthCoordinator.self) private var auth
    @Environment(LaunchCoordinator.self) private var launch
    @Environment(NotificationRouter.self) private var notifications
    @Environment(ShareImportCoordinator.self) private var shareImport
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var profile = ProfileGateViewModel()
    @State private var attempt = 0
    @State private var showUnsentChanges = false
    @State private var signOutFailed = false
    @State private var usesGateSplash: Bool?
    @State private var diaryLoaded: Bool = false
    @State private var freshlyOnboarded: Bool = false
    @State private var revealed: Bool = false
    @State private var diaryDeletionCoordinator = DiaryDeletionCoordinator()

    private var splashMotionDisabled: Bool {
        reduceMotion || launch.isFirstLaunchOfBuild
    }

    private var splashVisible: Bool {
        (usesGateSplash ?? false) && !revealed
    }

    private var splashReady: Bool {
        switch profile.stage {
        case .looking: false
        case .noAnswer, .onboarding: true
        case .diary: diaryLoaded
        }
    }

    var body: some View {
        ZStack {
            OnbBackground()
                .ignoresSafeArea()

            ZStack {
                resolvedContent
                    .transition(.opacity)
            }
            .animation(AppMotion.smooth(duration: AppMotion.Duration.authRoute), value: profile.stage)

            ZStack {
                if splashVisible {
                    LaunchSplash(
                        ready: splashReady,
                        motionDisabled: splashMotionDisabled,
                        logContext: "gate",
                        onFinished: handleSplashFinished
                    )
                    .transition(.opacity)
                }
            }
            .animation(AppMotion.standard(duration: AppMotion.Duration.onbFwd), value: revealed)
            .zIndex(1)
        }
        .environment(diaryDeletionCoordinator)
        .onAppear(perform: handleAppear)
        .unsentChangesAlert(isPresented: $showUnsentChanges) { signOut(losingUnsentChanges: true) }
        .alert("Couldn't sign out", isPresented: $signOutFailed) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Please try again.")
        }
        .task(id: attempt) { await profile.start() }
        .task { await ProfileRepository().fillCalculationWeight() }
        .onChange(of: profile.stage) { _, stage in handleStage(stage) }
    }

    @ViewBuilder private var resolvedContent: some View {
        switch profile.stage {
        case .looking where attempt == 0:
            EmptyView()
        case .looking, .noAnswer:
            AccountStatusView(
                title: "We can't reach your diary yet",
                message: """
                Check your internet connection. Your data is safe, \
                and this screen goes away as soon as we get an answer.
                """,
                isBusy: profile.stage == .looking,
                onRetry: retry,
                onSignOut: { signOut(losingUnsentChanges: false) }
            )
            .onAppear { launch.markReady(.waiting) }
        case .diary:
            MainTabView(
                uid: uid,
                freshlyOnboarded: freshlyOnboarded,
                onDiaryReady: handleDiaryReady
            )
        case .onboarding:
            OnboardingFlowView(uid: uid, onFinished: handleOnboardingFinished)
                .onAppear { launch.markReady(.onboarding) }
        }
    }

    private func handleAppear() {
        guard usesGateSplash == nil else { return }
        usesGateSplash = launch.overlayDismissed
    }

    private func retry() {
        attempt += 1
        Task { await SyncScheduler.shared.refresh() }
    }

    private func handleStage(_ stage: ProfileGateViewModel.Stage) {
        guard stage == .diary, !freshlyOnboarded else { return }
        if !notifications.weighInRequested, !shareImport.hasPendingImport {
            launch.awaitLanding()
        }
        launch.markReady(.prefetch)
    }

    private func handleDiaryReady() {
        guard !diaryLoaded else { return }
        diaryLoaded = true
    }

    private func handleOnboardingFinished() {
        freshlyOnboarded = true
    }

    private func signOut(losingUnsentChanges: Bool) {
        Task {
            do {
                try await auth.signOut(losingUnsentChanges: losingUnsentChanges)
            } catch AuthError.unsentChanges {
                showUnsentChanges = true
            } catch {
                signOutFailed = true
            }
        }
    }

    private func handleSplashFinished() {
        guard !revealed else { return }
        revealed = true
    }
}
