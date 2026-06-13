import OSLog
import SwiftUI

struct RootView: View {

    private static let logger: Logger = .caloriest(.appLifecycle)

    @Environment(AuthCoordinator.self) private var auth
    @Environment(LaunchCoordinator.self) private var launch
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
        .task { await auth.observe() }
        .task { await launch.runSafetyTimeout() }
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

    private var preferredColorScheme: ColorScheme? {
        switch appearance {
        case "dark": .dark
        case "light": .light
        default: nil
        }
    }
}
