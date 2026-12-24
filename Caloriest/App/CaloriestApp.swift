import OSLog
import SwiftUI

@main
struct CaloriestApp: App {

    private static let logger: Logger = .caloriest(.appLifecycle)

    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    @State private var authCoordinator: AuthCoordinator
    @State private var launchCoordinator: LaunchCoordinator
    @State private var shareImportCoordinator: ShareImportCoordinator

    init() {
        Self.configureFrostedTabBarForLegacyOS()
        _authCoordinator = State(initialValue: AuthCoordinator())
        _launchCoordinator = State(initialValue: LaunchCoordinator())
        _shareImportCoordinator = State(initialValue: ShareImportCoordinator())
    }

    private static func configureFrostedTabBarForLegacyOS() {
        if #unavailable(iOS 26.0) {
            let frosted = UITabBarAppearance()
            frosted.configureWithDefaultBackground()
            UITabBar.appearance().standardAppearance = frosted
            UITabBar.appearance().scrollEdgeAppearance = frosted
        }
    }

    private func handleOpenURL(_ url: URL) {
        _ = shareImportCoordinator.handleIncoming(url: url)
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(authCoordinator)
                .environment(launchCoordinator)
                .environment(shareImportCoordinator)
                .environment(appDelegate.notificationRouter)
                .onOpenURL(perform: handleOpenURL)
            #if DEBUG
                .task {
                    if let link = DemoMode.openedLink { handleOpenURL(link) }
                }
            #endif
        }
    }
}
