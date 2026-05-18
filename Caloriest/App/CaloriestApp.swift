import SwiftUI
import FirebaseCore
import FirebaseAppCheck
import GoogleSignIn

@main
struct CaloriestApp: App {

    @State private var authCoordinator: AuthCoordinator

    init() {

        #if DEBUG
        let factory: AppCheckProviderFactory = AppCheckDebugProviderFactory()
        #else
        let factory: AppCheckProviderFactory = AppAttestProviderFactory()
        #endif
        AppCheck.setAppCheckProviderFactory(factory)
        FirebaseApp.configure()

        if let clientID = FirebaseApp.app()?.options.clientID {
            GIDSignIn.sharedInstance.configuration = GIDConfiguration(clientID: clientID)
        }

        _authCoordinator = State(initialValue: AuthCoordinator())
    }

    var body: some Scene {
        WindowGroup {
            EmptyView()
                .environment(authCoordinator)
                .onOpenURL { url in
                    GIDSignIn.sharedInstance.handle(url)
                }
        }
    }
}
