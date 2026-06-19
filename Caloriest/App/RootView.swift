import OSLog
import SwiftUI

struct RootView: View {

    private static let logger: Logger = .caloriest(.appLifecycle)

    @Environment(AuthCoordinator.self) private var auth
    @Environment(LaunchCoordinator.self) private var launch
    @Environment(ShareImportCoordinator.self) private var shareImport
    @AppStorage("appearance") private var appearance: String = "system"

    var body: some View {
        ZStack {
            routeContent

            if !launch.overlayDismissed {
                LaunchView()
                    .transition(.opacity)
                    .zIndex(1)
            }
        }
        .animation(AppMotion.Launch.overlayFade, value: launch.overlayDismissed)
        .preferredColorScheme(preferredColorScheme)
        .transaction { txn in
            if UITestEnvironment.shouldDisableAnimations || launch.isFirstLaunchOfBuild {
                txn.animation = nil
            }
        }
        .sheet(isPresented: importSheetPresented, onDismiss: handleImportDismiss) {
            importSheetContent
        }
        .task { await auth.observe() }
        .task { await launch.runSafetyTimeout() }
        .task { await ProxyPrewarmer.prewarm() }
        .task { await warmQRPipeline() }
        .onChange(of: auth.state) { _, newState in
            switch newState {
            case .loading:
                Self.logger.info("[App] RootView route: loading")
            case .signedOut:
                Self.logger.info("[App] RootView route: signedOut")
            case let .signedIn(uid):
                Self.logger.info("[App] RootView route: signedIn uid=\(uid, privacy: .private)")
            }
        }
    }

    private var routeContent: some View {
        Group {
            switch auth.state {
            case .loading:
                AppColor.bgBase.ignoresSafeArea()
            case .signedOut:
                WelcomeView()
            case let .signedIn(uid):
                SignedInGate(uid: uid)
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
        case let .pending(dishes):
            if let uid = signedInUid {
                RecipeImportSheet(uid: uid, dishes: dishes, onDismiss: dismissImport)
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
        guard shareImport.isRetryable else { return nil }
        return handleImportRetry
    }

    private func handleImportRetry() {
        Self.logger.info("[App] RootView import retry")
        shareImport.retry()
    }

    private func handleImportDismiss() {
        if shareImport.hasPendingImport {
            Self.logger.info("[App] RootView import sheet dismissed — clearing pending import")
            shareImport.clear()
        }
    }

    private func dismissImport() {
        Self.logger.info("[App] RootView import sheet explicit dismiss")
        shareImport.clear()
    }

    private func warmQRPipeline() async {
        guard !RepositoryFactory.isUITestBypassActive else { return }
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
