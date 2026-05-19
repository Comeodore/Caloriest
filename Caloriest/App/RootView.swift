import SwiftUI
import OSLog

struct RootView: View {

    @Environment(AuthCoordinator.self) private var auth

    private static let logger = Logger(subsystem: "com.caloriest.app", category: "App.Lifecycle")

    var body: some View {
        Group {
            switch auth.state {
            case .loading:
                AppColor.bgBase.ignoresSafeArea()
            case .signedOut:
                WelcomeView()
            case .signedIn(let uid):
                SignedInGate(uid: uid)
            }
        }
        .transition(.opacity.combined(with: .scale(scale: 0.98)))
        .animation(AppMotion.smooth(duration: AppMotion.Duration.authRoute), value: auth.state)
        .task { await auth.observe() }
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
