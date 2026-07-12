import SwiftUI

struct SignedInGate: View {

    let uid: String

    @Environment(AuthCoordinator.self) private var auth
    @Environment(LaunchCoordinator.self) private var launch
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var user: AppUser?
    @State private var profileComplete: Bool?
    @State private var usesGateSplash: Bool?
    @State private var diaryLoaded: Bool = false
    @State private var freshlyOnboarded: Bool = false
    @State private var revealed: Bool = false
    @State private var prefetchStarted: Bool = false
    @State private var diaryDeletionCoordinator = DiaryDeletionCoordinator()
    @State private var prefetcher = LaunchPrefetcher()

    private var splashMotionDisabled: Bool {
        reduceMotion || launch.isFirstLaunchOfBuild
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
        .task(id: shouldPrefetch) { await runPrefetchIfNeeded() }
    }

    private var shouldPrefetch: Bool {
        profileComplete == .some(true) && !freshlyOnboarded
    }

    @ViewBuilder private var resolvedContent: some View {
        switch profileComplete {
        case .none:
            OnbBackground()
                .ignoresSafeArea()
        case .some(true):
            MainTabView(
                uid: uid,
                user: user,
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
        usesGateSplash = launch.overlayDismissed
    }

    private func observeProfile() async {
        let repo = ProfileRepository()
        for await nextUser in repo.observeUser(uid: uid) {
            guard !auth.isDeletingAccount else {
                continue
            }
            user = nextUser
            let next = nextUser?.profileComplete ?? false
            if profileComplete != next {
                profileComplete = next
            }
        }
    }

    private func runPrefetchIfNeeded() async {
        guard shouldPrefetch, !prefetchStarted else { return }
        prefetchStarted = true
        await prefetcher.prefetch(uid: uid, day: .today())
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
        profileComplete = true
    }

    private func handleSplashFinished() {
        guard !revealed else { return }
        revealed = true
    }
}
