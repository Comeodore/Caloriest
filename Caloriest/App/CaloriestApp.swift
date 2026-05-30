import FirebaseAppCheck
import FirebaseCore
import GoogleSignIn
import OSLog
import SwiftUI

@main
struct CaloriestApp: App {

    private static let logger = Logger(subsystem: "com.caloriest.app", category: "App.Lifecycle")

    @State private var authCoordinator: AuthCoordinator

    init() {
        Self.logger.info("[App] CaloriestApp.init starting")
        UITestEnvironment.logSnapshot()

        if UITestEnvironment.shouldDisableAnimations {
            UIView.setAnimationsEnabled(false)
            Self.logger.info("[App] UI-test mode — UIView animations disabled")
        }

        if UITestEnvironment.isRunningUITests, UITestEnvironment.shouldResetState {
            UITestDiaryStore.shared.reset()
        }

        #if DEBUG
        let factory: AppCheckProviderFactory = AppCheckDebugProviderFactory()
        Self.logger.info("[App] App Check provider set: AppCheckDebugProviderFactory")
        #else
        let factory: AppCheckProviderFactory = AppAttestProviderFactory()
        Self.logger.info("[App] App Check provider set: AppAttestProviderFactory")
        #endif
        AppCheck.setAppCheckProviderFactory(factory)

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
        Self.logger.info("[App] AuthCoordinator wired")
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(authCoordinator)
                .onOpenURL { url in
                    Self.logger.info("[App] onOpenURL handing to GIDSignIn")
                    GIDSignIn.sharedInstance.handle(url)
                }
        }
    }
}
