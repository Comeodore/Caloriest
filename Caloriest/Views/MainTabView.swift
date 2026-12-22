import FirebaseFirestore
import SwiftUI

struct MainTabView: View {

    let uid: String
    let user: AppUser?
    let freshlyOnboarded: Bool
    let onDiaryReady: () -> Void

    @Environment(AuthCoordinator.self) private var auth
    @Environment(LaunchCoordinator.self) private var launch
    @Environment(NotificationRouter.self) private var notifications
    @Environment(ShareImportCoordinator.self) private var shareImport
    @FirestoreQuery private var dishes: [Dish]
    @State private var selected: MainTab = .calories
    @State private var calendarOpen = false
    @State private var dayClock = DayClock()

    init(
        uid: String,
        user: AppUser? = nil,
        freshlyOnboarded: Bool = false,
        onDiaryReady: @escaping () -> Void = {}
    ) {
        self.uid = uid
        self.user = user
        self.freshlyOnboarded = freshlyOnboarded
        self.onDiaryReady = onDiaryReady
        self._dishes = FirestoreQuery(
            collectionPath: "users/\(uid)/dishes",
            predicates: [.order(by: "name", descending: false)],
            decodingFailureStrategy: .ignore
        )
    }

    var body: some View {
        ZStack {
            tabView

            if !launch.overlayDismissed {
                prewarmLayer
            }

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
                    tabContent(ProfileView(uid: uid, user: user))
                }
            }
            .tint(AppColor.accentSystem)
            .modifier(TabBarMinimizeOnScroll(isOn: !(calendarOpen && selected == .calories)))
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
                tabContent(ProfileView(uid: uid, user: user))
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
            tabContent(ProfileView(uid: uid, user: user))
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
                calendarOpen: $calendarOpen,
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

    let isOn: Bool

    func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            content.tabBarMinimizeBehavior(isOn ? .onScrollDown : .never)
        } else {
            content
        }
    }
}
