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

    private struct AddTarget {
        let meal: Meal
        let day: CalendarDay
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

    @Stored(.profile) private var profile: PrivateProfile?
    @Stored(.latestWeight) private var latestWeight: WeightEntry?
    @Stored(.libraryFoods) private var libraryFoods: [Food]
    @Stored(.recentDiary) private var recentDiary: [DiaryEntry]
    @Stored(.recipes) private var dishes: [Dish]

    @State private var selection = DiaryDaySelection(today: .today(), at: AppClock.now())
    @State private var datePickerOpen = false
    @State private var addTarget: Presented<AddTarget>?
    @State private var editingEntry: Presented<DiaryEntry>?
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

    init(
        uid: String,
        freshlyOnboarded: Bool = false,
        onDiaryReady: @escaping () -> Void = {}
    ) {
        self.uid = uid
        self.freshlyOnboarded = freshlyOnboarded
        self.onDiaryReady = onDiaryReady
        self._didInitialLoad = State(initialValue: freshlyOnboarded)
        self._displayedContent = State(initialValue: freshlyOnboarded ? .loaded([]) : .loading)
    }

    private var selectedDay: CalendarDay {
        selection.day
    }

    private var todayDay: CalendarDay {
        dayClock.today
    }

    private var latestWeightKg: Double? {
        latestWeight?.kg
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
                meal: target.value.meal,
                uid: uid,
                day: target.value.day,
                libraryFoods: libraryFoods,
                dishes: dishes,
                recentDiary: recentDiary.filter { $0.id.flatMap { deletions.pending[$0] } == nil }
            )
            .presentationDetents([.large])
            .id(target.id)
        }
        .sheet(item: $editingEntry, onDismiss: handleFoodSheetDismiss) { editing in
            EditEntryView(entry: editing.value, uid: uid) { entryToDelete = editing.value }
                .presentationDetents([.large])
                .id(editing.id)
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
        ProfileRepository().recordTarget(change.target, on: todayDay)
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
        let fromFinger = slidesFromFinger
        slidesFromFinger = false
        if let cached = entriesByDay[newDay] {
            slide(to: newDay, showing: cached, fromFinger: fromFinger)
            return
        }
        Task {
            let entries = await DiaryRepository().entries(on: newDay)
            guard selectedDay == newDay else { return }
            slide(to: newDay, showing: entriesByDay[newDay] ?? entries, fromFinger: fromFinger)
        }
    }

    private func slide(to day: CalendarDay, showing entries: [DiaryEntry], fromFinger: Bool) {
        entriesByDay[day] = entries
        withAnimation(fromFinger ? AppMotion.dayPageFromFinger : AppMotion.dayPage) {
            dayDrag.release()
            displayedDay = day
            displayedContent = .loaded(entries)
        }
        cacheNeighbours(of: day)
    }

    private func cacheNeighbours(of day: CalendarDay) {
        for neighbour in [day.adding(days: -1), day.adding(days: 1)] where entriesByDay[neighbour] == nil {
            Task {
                let entries = await DiaryRepository().entries(on: neighbour)
                if entriesByDay[neighbour] == nil { entriesByDay[neighbour] = entries }
            }
        }
    }

    private func reconcileDisplayedDay() {
        guard let loadedDay = dayViewModel.loadedDay, loadedDay == selectedDay else { return }
        entriesByDay[loadedDay] = dayViewModel.entries
        prefetchCachedDayImages()
        if !didInitialLoad {
            displayedDay = loadedDay
            displayedContent = .loaded(dayViewModel.entries)
            cacheNeighbours(of: loadedDay)
            onDiaryReady()
            withAnimation(launch.landing == .none ? AppMotion.ease(duration: AppMotion.Duration.ringDashoffset) : nil) {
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

    private func handleAddTap(_ meal: Meal) {
        selection.noteUse(at: AppClock.now())
        isCoveredBySheet = true
        addTarget = Presented(AddTarget(meal: meal, day: selectedDay))
    }

    private func handleEditTap(_ entry: DiaryEntry) {
        selection.noteUse(at: AppClock.now())
        isCoveredBySheet = true
        editingEntry = Presented(entry)
    }

    private func handleFoodSheetDismiss() {
        selection.noteUse(at: AppClock.now())
        revealDiary()
        refreshFoodsOnceRowsSettle()
    }

    private func refreshFoodsOnceRowsSettle() {
        Task {
            try? await Task.sleep(for: .seconds(AppMotion.Duration.rowsSettle))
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
