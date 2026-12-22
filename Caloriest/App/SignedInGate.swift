import SwiftUI

struct SignedInGate: View {

    let uid: String

    @Environment(AuthCoordinator.self) private var auth
    @Environment(LaunchCoordinator.self) private var launch
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var profile = ProfileGateViewModel()
    @State private var attempt = 0
    @State private var showUnsentChanges = false
    @State private var signOutFailed = false
    @State private var usesGateSplash: Bool?
    @State private var diaryLoaded: Bool = false
    @State private var freshlyOnboarded: Bool = false
    @State private var revealed: Bool = false
    @State private var prefetchStarted: Bool = false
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
        case .noAnswer, .unreadable, .onboarding: true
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
        .unsentChangesAlert(isPresented: $showUnsentChanges) { signOut(losingUnsentChanges: true) }
        .alert("Couldn't sign out", isPresented: $signOutFailed) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Please try again.")
        }
        .task(id: attempt) { await profile.start(uid: uid) }
        .task(id: shouldPrefetch) { await runPrefetchIfNeeded() }
    }

    private var shouldPrefetch: Bool {
        profile.stage == .diary && !freshlyOnboarded
    }

    @ViewBuilder private var resolvedContent: some View {
        switch profile.stage {
        case .looking where attempt == 0:
            EmptyView()
        case .looking, .noAnswer:
            AccountStatusView(
                title: "We can't reach your diary yet",
                message: "Check your internet connection. Your data is safe, and this screen goes away as soon as we get an answer.",
                isBusy: profile.stage == .looking,
                onRetry: retry,
                onSignOut: { signOut(losingUnsentChanges: false) }
            )
            .onAppear { launch.markReady(.waiting) }
        case .unreadable:
            AccountStatusView(
                title: "We couldn't open your profile",
                message: "Your data is safe. Install the latest version of Caloriest or try again later.",
                isBusy: false,
                onRetry: retry,
                onSignOut: { signOut(losingUnsentChanges: false) }
            )
            .onAppear { launch.markReady(.waiting) }
        case .diary:
            MainTabView(
                uid: uid,
                user: profile.user,
                freshlyOnboarded: freshlyOnboarded,
                onDiaryReady: handleDiaryReady
            )
        case .onboarding where auth.unfinishedDeletionUid == uid:
            AccountStatusView(
                title: auth.isDeletingAccount ? "Deleting your account…" : "Your account isn't deleted yet",
                message: "Your data is gone, but the account itself is still there. Connect to the internet and try again to finish.",
                isBusy: auth.isDeletingAccount,
                onRetry: finishDeletion,
                onSignOut: { signOut(losingUnsentChanges: true) }
            )
            .onAppear { launch.markReady(.waiting) }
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
        Task { await ProfileRepository().reconnect() }
    }

    private func runPrefetchIfNeeded() async {
        guard shouldPrefetch, !prefetchStarted else { return }
        prefetchStarted = true
        await LaunchPrefetcher().prefetch(uid: uid, day: .today())
        guard !Task.isCancelled else {
            return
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

    private func finishDeletion() {
        Task { try? await auth.deleteAccount(uid: uid) }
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
