import FirebaseCore
import GoogleSignIn
import OSLog
import SwiftUI

@main
struct CaloriestApp: App {

    private static let logger: Logger = .caloriest(.appLifecycle)

    @State private var authCoordinator: AuthCoordinator
    @State private var launchCoordinator: LaunchCoordinator
    @State private var shareImportCoordinator: ShareImportCoordinator

    init() {
        Self.logger.info("[App] CaloriestApp.init starting")
        UITestEnvironment.logSnapshot()

        if UITestEnvironment.shouldDisableAnimations {
            UIView.setAnimationsEnabled(false)
            Self.logger.info("[App] UI-test mode — UIView animations disabled")
        }

        if UITestEnvironment.isRunningUITests, UITestEnvironment.shouldResetState {
            UITestDiaryStore.shared.reset()
            UITestDishStore.shared.reset()
            UITestIngredientStore.shared.reset()
        }

        Self.logger.notice("[App] App Check provider not set — deferred until launch (CLAUDE.md §10)")

        Self.configureFrostedTabBarForLegacyOS()

        FirebaseApp.configure()
        Self.logger.info("[App] FirebaseApp.configure() done")

        if UITestEnvironment.isRunningUITests {
            Self.logger.info("[App] UI-test mode — skipping GIDSignIn configuration")
        } else if let clientID = FirebaseApp.app()?.options.clientID {
            GIDSignIn.sharedInstance.configuration = GIDConfiguration(clientID: clientID)
            Self.logger.info("[App] GIDSignIn configured")
        } else {
            Self.logger.error("[App] GIDSignIn missing clientID from FirebaseApp options")
        }

        _authCoordinator = State(initialValue: AuthCoordinator())
        _launchCoordinator = State(initialValue: LaunchCoordinator())
        _shareImportCoordinator = State(initialValue: ShareImportCoordinator())
        Self.logger.info("[App] AuthCoordinator + LaunchCoordinator + ShareImportCoordinator wired")
    }

    private static func configureFrostedTabBarForLegacyOS() {
        if #unavailable(iOS 26.0) {
            let frosted = UITabBarAppearance()
            frosted.configureWithDefaultBackground()
            UITabBar.appearance().standardAppearance = frosted
            UITabBar.appearance().scrollEdgeAppearance = frosted
            Self.logger.info("[App] Frosted tab bar appearance configured for pre-iOS 26")
        }
    }

    private func handleOpenURL(_ url: URL) {
        if url.isFileURL {
            if shareImportCoordinator.handleIncoming(fileURL: url) {
                Self.logger.info("[App] onOpenURL consumed by ShareImport (file)")
                return
            }
        } else if shareImportCoordinator.handleIncoming(url: url) {
            Self.logger.info("[App] onOpenURL consumed by ShareImport (url)")
            return
        }
        Self.logger.info("[App] onOpenURL handing to GIDSignIn")
        GIDSignIn.sharedInstance.handle(url)
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(authCoordinator)
                .environment(launchCoordinator)
                .environment(shareImportCoordinator)
                .onOpenURL(perform: handleOpenURL)
        }
    }
}
