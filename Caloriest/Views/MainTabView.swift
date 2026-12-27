import SwiftUI

struct MainTabView: View {

    let uid: String
    let freshlyOnboarded: Bool
    let onDiaryReady: () -> Void

    @Environment(AuthCoordinator.self) private var auth
    @Environment(LaunchCoordinator.self) private var launch
    @Environment(NotificationRouter.self) private var notifications
    @Environment(ShareImportCoordinator.self) private var shareImport
    @Stored(.recipes) private var dishes: [Dish]
    @State private var selected: MainTab = .calories
    @State private var dayClock = DayClock()

    init(
        uid: String,
        freshlyOnboarded: Bool = false,
        onDiaryReady: @escaping () -> Void = {}
    ) {
        self.uid = uid
        self.freshlyOnboarded = freshlyOnboarded
        self.onDiaryReady = onDiaryReady
    }

    var body: some View {
        ZStack {
            tabView

            TabsPrewarm(isNeeded: selected == .calories) { prewarmLayer }

            if auth.isDeletingAccount {
                deletingOverlay
                    .transition(.opacity)
            }
        }
        .animation(AppMotion.ease(duration: AppMotion.Duration.backdropFade), value: auth.isDeletingAccount)
        .environment(dayClock)
        .task { await dayClock.run() }
        .onAppear { routeWeighInRequestIfNeeded() }
        .onChange(of: notifications.weighInRequested) { _, _ in routeWeighInRequestIfNeeded() }
        .onChange(of: selected) { _, _ in launch.endLanding() }
        .onChange(of: shareImport.finishedImports) { _, _ in selected = .recipes }
    }

    @ViewBuilder
    private var tabView: some View {
        if #available(iOS 18.0, *) {
            TabView(selection: $selected) {
                Tab(MainTab.calories.label, systemImage: caloriesSymbol, value: MainTab.calories) {
                    caloriesTab
                }
                Tab(MainTab.weight.label, systemImage: weightSymbol, value: MainTab.weight) {
                    tabContent(WeightView(uid: uid))
                }
                Tab(MainTab.recipes.label, systemImage: recipesSymbol, value: MainTab.recipes) {
                    RecipesTabView(uid: uid, dishes: dishes)
                }
                Tab(MainTab.profile.label, systemImage: profileSymbol, value: MainTab.profile) {
                    tabContent(ProfileView(uid: uid))
                }
            }
            .tint(AppColor.accentSystem)
            .modifier(TabBarMinimizeOnScroll())
        } else {
            TabView(selection: $selected) {
                caloriesTab
                    .tag(MainTab.calories)
                    .tabItem {
                        Label(MainTab.calories.label, systemImage: caloriesSymbol)
                    }
                tabContent(WeightView(uid: uid))
                    .tag(MainTab.weight)
                    .tabItem {
                        Label(MainTab.weight.label, systemImage: weightSymbol)
                    }
                RecipesTabView(uid: uid, dishes: dishes)
                    .tag(MainTab.recipes)
                    .tabItem {
                        Label(MainTab.recipes.label, systemImage: recipesSymbol)
                    }
                tabContent(ProfileView(uid: uid))
                    .tag(MainTab.profile)
                    .tabItem {
                        Label(MainTab.profile.label, systemImage: profileSymbol)
                    }
            }
            .tint(AppColor.accentSystem)
        }
    }

    private var prewarmLayer: some View {
        ZStack {
            tabContent(WeightView(uid: uid, prewarm: true))
            RecipesTabView(uid: uid, dishes: dishes, prewarm: true)
            tabContent(ProfileView(uid: uid))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .opacity(0)
        .allowsHitTesting(false)
    }

    private var caloriesTab: some View {
        tabContent(
            CaloriesView(
                uid: uid,
                freshlyOnboarded: freshlyOnboarded,
                onDiaryReady: onDiaryReady
            )
        )
    }

    private func tabContent(_ screen: some View) -> some View {
        NavigationStack { screen }
    }

    private var caloriesSymbol: String {
        selected == .calories ? "flame.fill" : "flame"
    }

    private var weightSymbol: String {
        "figure"
    }

    private var recipesSymbol: String {
        selected == .recipes ? "book.pages.fill" : "book.pages"
    }

    private var profileSymbol: String {
        selected == .profile ? "person.crop.circle.fill" : "person.crop.circle"
    }

    private var deletingOverlay: some View {
        ZStack {
            Rectangle()
                .fill(.thinMaterial)
                .ignoresSafeArea()

            VStack(spacing: 14) {
                ProgressView()
                    .controlSize(.large)
                    .tint(AppColor.textPrimary)
                Text("Deleting account…")
                    .font(AppFont.subhead)
                    .foregroundStyle(AppColor.textSecondary)
            }
        }
        .contentShape(Rectangle())
    }

    private func routeWeighInRequestIfNeeded() {
        guard notifications.weighInRequested else { return }
        selected = .weight
    }
}

private struct TabBarMinimizeOnScroll: ViewModifier {

    func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            content.tabBarMinimizeBehavior(.onScrollDown)
        } else {
            content
        }
    }
}

private struct TabsPrewarm<Tabs: View>: View {

    let isNeeded: Bool
    @ViewBuilder let tabs: Tabs

    @Environment(LaunchCoordinator.self) private var launch
    @State private var isPrewarming: Bool = false
    @State private var isDone: Bool = false

    var body: some View {
        ZStack {
            if isPrewarming { tabs }
        }
        .task(id: launch.landing == .none) { await prewarm() }
    }

    private func prewarm() async {
        guard launch.landing == .none, !isDone else { return }
        try? await Task.sleep(for: .seconds(AppMotion.Duration.tabsPrewarmLead))
        guard !Task.isCancelled else { return }
        isDone = true
        guard isNeeded else { return }
        isPrewarming = true
        try? await Task.sleep(for: .seconds(AppMotion.Duration.tabsPrewarm))
        isPrewarming = false
    }
}
