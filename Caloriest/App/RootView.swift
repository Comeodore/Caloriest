import SwiftUI

struct RootView: View {

    @Environment(AuthCoordinator.self) private var auth
    @Environment(LaunchCoordinator.self) private var launch
    @Environment(ShareImportCoordinator.self) private var shareImport
    @Environment(NotificationRouter.self) private var notifications
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage("appearance") private var appearance: String = "system"

    private let weighInScheduler = WeighInReminderScheduler()

    var body: some View {
        ZStack {
            routeContent

            ZStack {
                if !launch.overlayDismissed {
                    LaunchView()
                        .transition(.opacity)
                }
            }
            .animation(AppMotion.Launch.overlayFade, value: launch.overlayDismissed)
            .zIndex(1)
        }
        .overlay(alignment: .top) { WriteFailureBanner() }
        .preferredColorScheme(preferredColorScheme)
        .sheet(isPresented: importSheetPresented, onDismiss: handleImportDismiss) {
            importSheetContent
        }
        .task { await auth.observe() }
        .task { await launch.runSafetyTimeout() }
        .task { await ProxyAPI.prewarm() }
        .task { await warmQRPipeline() }
        .task { await syncWeighInReminders() }
        .onChange(of: scenePhase) { _, phase in handleScenePhase(phase) }
        .onChange(of: auth.state) { _, _ in handleAuthChange() }
        .onChange(of: notifications.weighInRequested) { _, _ in discardUnconsumableWeighInRequest() }
    }

    private var routeContent: some View {
        Group {
            switch auth.state {
            case .signedOut:
                WelcomeView()
            case let .signedIn(uid):
                SignedInGate(uid: uid)
                    .id(uid)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(OnbBackground().ignoresSafeArea())
        .transition(.opacity)
        .animation(AppMotion.smooth(duration: AppMotion.Duration.authRoute), value: auth.state)
    }

    private var signedInUid: String? {
        if case let .signedIn(uid) = auth.state { return uid }
        return nil
    }

    private var importSheetPresented: Binding<Bool> {
        Binding(
            get: { signedInUid != nil && shareImport.hasPendingImport },
            set: { isPresented in
                if !isPresented { shareImport.clear() }
            }
        )
    }

    @ViewBuilder
    private var importSheetContent: some View {
        switch shareImport.state {
        case .loading:
            RecipeImportLoadingSheet()
        case let .pending(shared):
            if let token = shareImport.pendingToken {
                RecipeImportSheet(token: token, shared: shared, onAdded: shareImport.finish, onDismiss: dismissImport)
            }
        case let .failed(reason):
            RecipeImportFailureSheet(
                reason: reason,
                onRetry: retryHandler,
                onDismiss: dismissImport
            )
        case .idle:
            EmptyView()
        }
    }

    private var retryHandler: (() -> Void)? {
        guard case let .failed(reason) = shareImport.state, reason.canBeTriedAgain else { return nil }
        return handleImportRetry
    }

    private func handleImportRetry() {
        shareImport.retry()
    }

    private func handleImportDismiss() {
        if shareImport.hasPendingImport {
            shareImport.clear()
        }
    }

    private func dismissImport() {
        shareImport.clear()
    }

    private func handleScenePhase(_ phase: ScenePhase) {
        guard phase == .active || phase == .background else { return }
        Task { await syncWeighInReminders() }
        guard phase == .active else { return }
        Task { await SyncScheduler.shared.refresh() }
    }

    private func discardUnconsumableWeighInRequest() {
        guard notifications.weighInRequested, case .signedOut = auth.state else { return }
        notifications.clearWeighIn()
    }

    private func handleAuthChange() {
        if signedInUid != nil { shareImport.signedIn() }
        discardUnconsumableWeighInRequest()
        Task { await syncWeighInReminders() }
    }

    private func syncWeighInReminders() async {
        guard let uid = signedInUid else {
            await weighInScheduler.sync(.default)
            return
        }
        let loggedToday = await RepositoryFactory.weightRepository().hasWeight(uid: uid, day: .today())
        await weighInScheduler.sync(.stored(), loggedToday: loggedToday)
    }

    private func warmQRPipeline() async {
        await Task.detached(priority: .background) {
            RecipeShareViewModel.warm()
        }.value
    }

    private var preferredColorScheme: ColorScheme? {
        switch appearance {
        case "dark": .dark
        case "light": .light
        default: nil
        }
    }
}
