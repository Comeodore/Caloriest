import OSLog
import SwiftUI

struct RootView: View {

    private static let logger = Logger(subsystem: "com.caloriest.app", category: "App.Lifecycle")

    @Environment(AuthCoordinator.self) private var auth

    var body: some View {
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
        .transition(.opacity.combined(with: .scale(scale: 0.98)))
        .animation(AppMotion.smooth(duration: AppMotion.Duration.authRoute), value: auth.state)
        .task { await auth.observe() }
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
}
