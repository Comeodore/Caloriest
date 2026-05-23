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
        Self.logger.info("CaloriestApp.init starting")

        #if DEBUG
        let factory: AppCheckProviderFactory = AppCheckDebugProviderFactory()
        Self.logger.info("App Check provider set: AppCheckDebugProviderFactory")
        #else
        let factory: AppCheckProviderFactory = AppAttestProviderFactory()
        Self.logger.info("App Check provider set: AppAttestProviderFactory")
        #endif
        AppCheck.setAppCheckProviderFactory(factory)

        FirebaseApp.configure()
        Self.logger.info("FirebaseApp.configure() done")

        if let clientID = FirebaseApp.app()?.options.clientID {
            GIDSignIn.sharedInstance.configuration = GIDConfiguration(clientID: clientID)
            Self.logger.info("GIDSignIn configured")
        } else {
            Self.logger.error("GIDSignIn missing clientID from FirebaseApp options")
        }

        _authCoordinator = State(initialValue: AuthCoordinator())
        Self.logger.info("AuthCoordinator wired")
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(authCoordinator)
                .onOpenURL { url in
                    Self.logger.info("onOpenURL handing to GIDSignIn")
                    GIDSignIn.sharedInstance.handle(url)
                }
        }
    }
}
