import SwiftUI
import OSLog

struct RootView: View {

    @Environment(AuthCoordinator.self) private var auth

    private static let logger = Logger(subsystem: "com.caloriest.app", category: "App.Lifecycle")

    var body: some View {
        Group {
            switch auth.state {
            case .loading:
                AppColor.bgBase
                    .ignoresSafeArea()
                    .transition(.opacity)
            case .signedOut:
                WelcomeView()
                    .transition(.opacity)
            case .signedIn(let uid):
                SignedInGate(uid: uid)
                    .transition(.opacity)
            }
        }
        .animation(AppMotion.standard(duration: AppMotion.Duration.onbFwd), value: auth.state)
        .onChange(of: auth.state) { _, newState in
            switch newState {
            case .loading:
                Self.logger.info("RootView route: loading")
            case .signedOut:
                Self.logger.info("RootView route: signedOut")
            case .signedIn(let uid):
                Self.logger.info("RootView route: signedIn uid=\(uid, privacy: .private)")
            }
        }
    }
}
