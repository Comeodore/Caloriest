import OSLog
import SwiftUI

struct MainTabView: View {

    private static let logger = Logger(subsystem: "com.caloriest.app", category: "App.Lifecycle")

    let uid: String

    @State private var selected: MainTab = .calories

    var body: some View {
        ZStack {
            OnbBackground()
                .ignoresSafeArea()

            content
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .safeAreaInset(edge: .bottom) {
                    CaloriestTabBar(selected: $selected)
                        .padding(.horizontal, 12)
                        .padding(.bottom, 4)
                }
        }
        .onAppear {
            Self.logger.info("[App] MainTab.appear uid=\(uid, privacy: .private)")
        }
        .onDisappear {
            Self.logger.info("[App] MainTab.disappear")
        }
        .onChange(of: selected) { _, newValue in
            Self.logger.info("[App] MainTab.tabChange: \(newValue.rawValue, privacy: .public)")
        }
    }

    private var content: some View {
        Group {
            switch selected {
            case .calories:
                CaloriesView(uid: uid)
            case .profile:
                ProfileView(uid: uid)
            }
        }
        .animation(nil, value: selected)
    }
}
