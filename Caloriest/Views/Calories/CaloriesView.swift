import FirebaseFirestore
import SwiftUI

struct CaloriesView: View {

    enum DayContent: Equatable {
        case loading
        case loaded([DiaryEntry])

        var isLoading: Bool {
            if case .loading = self { return true }
            return false
        }

        var entries: [DiaryEntry] {
            if case let .loaded(entries) = self { return entries }
            return []
        }

        func updated(to latest: [DiaryEntry], isCoveredBySheet: Bool) -> DayContent {
            guard isCoveredBySheet, !isLoading else { return .loaded(latest) }
            let remaining = Set(latest.map(\.id))
            return .loaded(entries.filter { remaining.contains($0.id) })
        }
    }

    private struct AddTarget: Identifiable {
        let meal: Meal
        let day: CalendarDay

        var id: String {
            day.iso + meal.rawValue
        }
    }

    static let fallbackDailyKcal: Int = 2000

    @Environment(LaunchCoordinator.self) private var launch
    @Environment(DayClock.self) private var dayClock
    @Environment(DiaryDeletionCoordinator.self) private var deletions
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let uid: String
    let freshlyOnboarded: Bool
    let onDiaryReady: () -> Void

    @FirestoreQuery private var profiles: [PrivateProfile]
    @FirestoreQuery private var latestWeights: [WeightEntry]
    @FirestoreQuery private var libraryFoods: [Food]
    @FirestoreQuery private var recentDiary: [DiaryEntry]
    @FirestoreQuery private var dishes: [Dish]

    @State private var selection = DiaryDaySelection(today: .today(), at: AppClock.now())
    @State private var datePickerOpen = false
    @State private var addTarget: AddTarget?
    @State private var editingEntry: DiaryEntry?
    @State private var isCoveredBySheet = false
    @State private var entryToDelete: DiaryEntry?
    @State private var dayViewModel = CaloriesDayViewModel()
    @State private var didInitialLoad: Bool
    @State private var displayedDay: CalendarDay = .today()
    @State private var displayedContent: DayContent
    @State private var entriesByDay: [CalendarDay: [DiaryEntry]] = [:]
    @State private var slideForward: Bool = true
    @State private var slidesFromFinger: Bool = false
    @State private var dayDrag = DayDrag()
    @State private var prefetcher = FoodImagePrefetcher()
    @State private var foodRefreshTick: Int = 0
    @State private var recordedChange: TargetHistory.Change?
    @AppStorage private var hasLoggedFood: Bool

    init(
        uid: String,
        freshlyOnboarded: Bool = false,
        onDiaryReady: @escaping () -> Void = {}
    ) {
        self.uid = uid
        self.freshlyOnboarded = freshlyOnboarded
        self.onDiaryReady = onDiaryReady
        self._hasLoggedFood = AppStorage(wrappedValue: false, "hasLoggedFood.\(uid)")
        self._didInitialLoad = State(initialValue: freshlyOnboarded)
        self._displayedContent = State(initialValue: freshlyOnboarded ? .loaded([]) : .loading)
        self._profiles = FirestoreQuery(collectionPath: "users/\(uid)/private", decodingFailureStrategy: .ignore)
        self._latestWeights = FirestoreQuery(
            collectionPath: "users/\(uid)/weights",
            predicates: [
                .order(by: "updatedAt", descending: true),
                .limit(to: 1)
            ],
            decodingFailureStrategy: .ignore
        )
        self._libraryFoods = FirestoreQuery(
            collectionPath: "users/\(uid)/foods",
            predicates: [.order(by: "name", descending: false)],
            decodingFailureStrategy: .ignore
        )
        self._recentDiary = FirestoreQuery(
            collectionPath: "users/\(uid)/diary",
            predicates: [
                .order(by: "updatedAt", descending: true),
                .limit(to: 200)
            ],
            decodingFailureStrategy: .ignore
        )
        self._dishes = FirestoreQuery(
            collectionPath: "users/\(uid)/dishes",
            predicates: [.order(by: "name", descending: false)],
            decodingFailureStrategy: .ignore
        )
    }

    private var selectedDay: CalendarDay {
        selection.day
    }

    private var todayDay: CalendarDay {
        dayClock.today
    }

    private var profile: PrivateProfile? {
        profiles.first
    }

    private var latestWeightKg: Double? {
        latestWeights.first?.kg
    }

    private var currentTarget: DayTarget? {
        profile?.target(weightKg: latestWeightKg, on: todayDay)
    }

    private var targetToRecord: TargetHistory.Change? {
        currentTarget.flatMap { (profile?.targetHistory ?? TargetHistory()).change(to: $0, on: todayDay) }
    }

    private func target(on day: CalendarDay) -> DayTarget? {
        guard day < todayDay else { return currentTarget }
        return profile?.targetHistory?.target(on: day) ?? currentTarget
    }

    var body: some View {
        ScrollView {
            dayContent
                .environment(\.diaryFoodRefreshTick, foodRefreshTick)
                .background(
                    DaySwipeRecognizer(onDrag: handleDayDrag, onSwipe: handleDaySwipe, onCancel: releaseDayDrag)
                )
                .padding(.bottom, 4)
        }
        .swipeToDeleteContainer()
        .scrollBounceBehavior(.basedOnSize)
        .scrollIndicators(.hidden)
        .tabHeader { dayTitle } actions: { headerActions }
        .overlay(alignment: .bottom) {
            UndoToastOverlay(id: deletions.visibleToast?.id, name: deletions.visibleToast?.foodName ?? "") {
                deletions.visibleToast.map { deletions.undo(entryId: $0.entryId) }
            }
                .padding(.bottom, 12)
        }
        .sheet(item: $addTarget, onDismiss: handleFoodSheetDismiss) { target in
            AddFoodSheet(
                meal: target.meal,
                uid: uid,
                day: target.day,
                libraryFoods: libraryFoods,
                dishes: dishes,
                recentDiary: recentDiary.filter { $0.id.flatMap { deletions.pending[$0] } == nil }
            )
            .presentationDetents([.large])
        }
        .sheet(item: $editingEntry, onDismiss: handleFoodSheetDismiss) { entry in
            EditEntryView(entry: entry, uid: uid) { entryToDelete = entry }
                .presentationDetents([.large])
        }
        .sheet(isPresented: $datePickerOpen) {
            DayPickerSheet(uid: uid, selected: selectedDay, onSelect: chooseDay)
        }
        .onChange(of: isSheetPresented) { _, isPresented in
            if !isPresented { revealDiaryAsTheSheetLeaves() }
        }
        .task(id: selectedDay) {
            await dayViewModel.start(uid: uid, day: selectedDay)
        }
        .onChange(of: isFirstMeal, initial: true) { _, isFirst in
            if !isFirst { hasLoggedFood = true }
        }
        .onChange(of: selectedDay) { oldDay, newDay in
            slideToTappedDay(from: oldDay, to: newDay)
        }
        .onChange(of: todayDay) { _, _ in
            followToday()
        }
        .onChange(of: targetToRecord, initial: true) { _, change in
            record(change)
        }
        .onChange(of: scenePhase) { oldPhase, newPhase in
            handleScenePhase(from: oldPhase, to: newPhase)
        }
        .onChange(of: dayViewModel.loadedDay) { _, _ in
            reconcileDisplayedDay()
        }
        .onChange(of: dayViewModel.entries) { _, _ in
            reconcileDisplayedDay()
        }
        .onAppear {
            if freshlyOnboarded {
                launch.markReady(.today)
                onDiaryReady()
            }
        }
    }

    private func record(_ change: TargetHistory.Change?) {
        guard let change, change != recordedChange else { return }
        recordedChange = change
        ProfileRepository().recordTarget(uid: uid, change: change)
    }

    private var isFirstMeal: Bool {
        !hasLoggedFood && recentDiary.isEmpty && displayedContent.entries.isEmpty
    }

    @ViewBuilder private var dayContent: some View {
        if didInitialLoad {
            pagedContent
        } else {
            CaloriesSkeleton()
                .transition(.opacity)
        }
    }

    private var pagedContent: some View {
        ZStack(alignment: .top) {
            dayBody(content: displayedContent)
                .id(displayedDay)
                .compositingGroup()
                .transition(pageTransition)
        }
        .modifier(DayDragOffset(drag: dayDrag))
        .frame(maxWidth: .infinity, alignment: .top)
        .clipped()
    }

    private func dayBody(content: DayContent) -> some View {
        let known = target(on: displayedDay)
        let target = known ?? .calculated(kcal: CaloriesView.fallbackDailyKcal)
        return ZStack(alignment: .top) {
            switch content {
            case .loading:
                CaloriesSkeleton()
                    .transition(.opacity)
            case let .loaded(entries):
                CaloriesDayPage(
                    uid: uid,
                    entries: entries,
                    dishes: dishes,
                    goalKcal: target.kcal,
                    goalMacros: target.macros,
                    goalPending: known == nil,
                    isFirstMeal: isFirstMeal,
                    onAddFirstMeal: handleFirstMealTap,
                    onAddToMeal: handleAddTap,
                    onEditEntry: handleEditTap
                )
                .transition(.opacity)
            }
        }
        .animation(AppMotion.ease(duration: AppMotion.Duration.coldDayReveal), value: content.isLoading)
    }

    private var pageTransition: AnyTransition {
        reduceMotion ? .opacity : .asymmetric(
            insertion: .move(edge: slideForward ? .trailing : .leading).combined(with: .opacity),
            removal: .move(edge: slideForward ? .leading : .trailing).combined(with: .opacity)
        )
    }

    private func slideToTappedDay(from oldDay: CalendarDay, to newDay: CalendarDay) {
        guard didInitialLoad else {
            dayDrag.release()
            return
        }
        slideForward = newDay > oldDay
        let cached = entriesByDay[newDay]
        let slide = slidesFromFinger ? AppMotion.standard(duration: AppMotion.Duration.dayPageSlide) : AppMotion.dayPage
        slidesFromFinger = false
        withAnimation(slide) {
            dayDrag.release()
            displayedDay = newDay
            displayedContent = cached.map(DayContent.loaded) ?? .loading
        }
    }

    private func reconcileDisplayedDay() {
        guard let loadedDay = dayViewModel.loadedDay, loadedDay == selectedDay else { return }
        entriesByDay[loadedDay] = dayViewModel.entries
        prefetchCachedDayImages()
        if !didInitialLoad {
            displayedDay = loadedDay
            displayedContent = .loaded(dayViewModel.entries)
            onDiaryReady()
            withAnimation(AppMotion.ease(duration: AppMotion.Duration.ringDashoffset)) {
                didInitialLoad = true
            }
            return
        }
        guard displayedDay == loadedDay else { return }
        withAnimation(displayedContent.isLoading ? nil : AppMotion.ease(duration: AppMotion.Duration.rowCollapse)) {
            displayedContent = displayedContent.updated(to: dayViewModel.entries, isCoveredBySheet: isCoveredBySheet)
        }
    }

    private func prefetchCachedDayImages() {
        let urls = FoodImagePrefetcher.imageURLs(from: entriesByDay.values.flatMap(\.self))
        prefetcher.prefetch(urls: urls)
    }

    private var dayTitle: some View {
        ZStack(alignment: .leading) {
            Text(titleText)
                .id(displayedDay)
                .transition(titleTransition)
        }
        .clipped()
    }

    private var titleTransition: AnyTransition {
        reduceMotion ? .opacity : .asymmetric(
            insertion: .offset(x: slideForward ? 30 : -30).combined(with: .opacity),
            removal: .offset(x: slideForward ? -30 : 30).combined(with: .opacity)
        )
    }

    private var headerActions: some ToolbarContent {
        ToolbarItemGroup(placement: .topBarTrailing) {
            if displayedDay != todayDay {
                Button("Today") { chooseDay(todayDay) }
            }
            Button("Choose a date", systemImage: "calendar") { datePickerOpen = true }
        }
    }

    private var titleText: String {
        displayedDay.title(relativeTo: todayDay, format: "EEE, d MMM")
    }

    private func followToday() {
        dayClock.refresh()
        selection.follow(today: dayClock.today, at: AppClock.now())
    }

    private func handleScenePhase(from oldPhase: ScenePhase, to newPhase: ScenePhase) {
        if oldPhase == .active {
            selection.noteUse(at: AppClock.now())
        } else if newPhase == .active {
            followToday()
        }
    }

    private func chooseDay(_ day: CalendarDay) {
        selection.choose(day, at: AppClock.now())
    }

    private func handleDayDrag(_ distance: CGFloat) {
        guard !reduceMotion else { return }
        dayDrag.follow(distance)
    }

    private func releaseDayDrag() {
        withAnimation(AppMotion.standard) { dayDrag.release() }
    }

    private func handleDaySwipe(_ offset: Int) {
        slidesFromFinger = true
        chooseDay(selectedDay.adding(days: offset))
    }

    private func handleFirstMealTap() {
        handleAddTap(.usual(atHour: AppCalendar.shared.component(.hour, from: AppClock.now())))
    }

    private func handleAddTap(_ meal: Meal) {
        selection.noteUse(at: AppClock.now())
        isCoveredBySheet = true
        addTarget = AddTarget(meal: meal, day: selectedDay)
    }

    private func handleEditTap(_ entry: DiaryEntry) {
        selection.noteUse(at: AppClock.now())
        isCoveredBySheet = true
        editingEntry = entry
    }

    private func handleFoodSheetDismiss() {
        selection.noteUse(at: AppClock.now())
        revealDiary()
        refreshFoodsOnceRowsSettle()
    }

    private func refreshFoodsOnceRowsSettle() {
        Task {
            try? await Task.sleep(for: .seconds(AppMotion.Duration.rowCollapse))
            foodRefreshTick += 1
        }
    }

    private var isSheetPresented: Bool {
        addTarget != nil || editingEntry != nil
    }

    private func revealDiaryAsTheSheetLeaves() {
        Task {
            try? await Task.sleep(for: .seconds(AppMotion.Duration.sheetClears))
            revealDiary()
        }
    }

    private func revealDiary() {
        guard isCoveredBySheet, !isSheetPresented else { return }
        isCoveredBySheet = false
        reconcileDisplayedDay()
        deleteChosenEntry()
    }

    private func deleteChosenEntry() {
        guard let entry = entryToDelete else { return }
        entryToDelete = nil
        withAnimation(AppMotion.ease(duration: AppMotion.Duration.rowCollapse)) {
            deletions.scheduleDeletion(
                of: entry,
                foodName: entry.name ?? "",
                repo: RepositoryFactory.diaryRepository(),
                uid: uid
            )
        }
    }
}
