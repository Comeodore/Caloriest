import CaloriestShared
import FirebaseFirestore
import OSLog
import SwiftUI

struct CaloriesView: View {

    enum DayContent: Equatable {
        case loading
        case loaded([DiaryEntry])

        var isLoading: Bool {
            if case .loading = self { return true }
            return false
        }
    }

    static let fallbackDailyKcal: Int = 2000

    private static let logger: Logger = .caloriest(.diary)

    @Environment(LaunchCoordinator.self) private var launch

    let uid: String
    let freshlyOnboarded: Bool
    let onDiaryReady: () -> Void

    @FirestoreQuery private var profiles: [PrivateProfile]
    @FirestoreQuery private var latestWeights: [WeightEntry]
    @FirestoreQuery private var libraryFoods: [Food]
    @FirestoreQuery private var recentDiary: [DiaryEntry]
    @FirestoreQuery private var dishes: [Dish]

    @State private var selectedDay: CalendarDay = .today()
    @State private var weekAnchor: CalendarDay = .today()
    @State private var calendarOpen: Bool = false
    @State private var addingMeal: Meal?
    @State private var editingEntry: DiaryEntry?
    @State private var dayViewModel = CaloriesDayViewModel()
    @State private var didInitialLoad: Bool
    @State private var displayedDay: CalendarDay = .today()
    @State private var displayedContent: DayContent
    @State private var entriesByDay: [CalendarDay: [DiaryEntry]] = [:]
    @State private var slideForward: Bool = true
    @State private var prefetcher = FoodImagePrefetcher()

    init(uid: String, freshlyOnboarded: Bool = false, onDiaryReady: @escaping () -> Void = {}) {
        self.uid = uid
        self.freshlyOnboarded = freshlyOnboarded
        self.onDiaryReady = onDiaryReady
        self._didInitialLoad = State(initialValue: freshlyOnboarded)
        self._displayedContent = State(initialValue: freshlyOnboarded ? .loaded([]) : .loading)
        self._profiles = FirestoreQuery(collectionPath: "users/\(uid)/private")
        self._latestWeights = FirestoreQuery(
            collectionPath: "users/\(uid)/weights",
            predicates: [
                .order(by: "updatedAt", descending: true),
                .limit(to: 1)
            ]
        )
        self._libraryFoods = FirestoreQuery(
            collectionPath: "users/\(uid)/foods",
            predicates: [.order(by: "name", descending: false)]
        )
        self._recentDiary = FirestoreQuery(
            collectionPath: "users/\(uid)/diary",
            predicates: [
                .order(by: "updatedAt", descending: true),
                .limit(to: 200)
            ]
        )
        self._dishes = FirestoreQuery(
            collectionPath: "users/\(uid)/dishes",
            predicates: [.order(by: "name", descending: false)]
        )
    }

    private var todayDay: CalendarDay {
        .today()
    }

    private var weekDays: [CalendarDay] {
        CaloriesView.mondayWeek(containing: weekAnchor)
    }

    private var profile: PrivateProfile? {
        profiles.first
    }

    private var latestWeightKg: Double? {
        latestWeights.first?.kg
    }

    private var computedGoalKcal: Int? {
        guard let profile, let latestWeightKg else { return nil }
        let dob = profile.dateOfBirth.dateValue()
        guard let age = AppCalendar.shared.dateComponents([.year], from: dob, to: Date()).year else {
            return nil
        }
        return DailyTarget.kcal(
            DailyTarget.Inputs(
                sex: profile.sex,
                weightKg: latestWeightKg,
                heightCm: profile.heightCm,
                age: age,
                activity: profile.activity,
                goal: profile.goal,
                deficitPct: profile.deficitPct
            )
        )
    }

    private var goalKcal: Int {
        profile?.manualDailyKcal ?? computedGoalKcal ?? CaloriesView.fallbackDailyKcal
    }

    private var goalPending: Bool {
        computedGoalKcal == nil && profile?.manualDailyKcal == nil
    }

    private var goalSplit: MacroSplit {
        profile?.macroSplit ?? MacroSplit.default
    }

    private var goalMacros: MacroGrams {
        if let manual = profile?.manualMacrosG {
            return MacroGrams(protein: manual.protein, fat: manual.fat, carbs: manual.carbs)
        }
        return MacroGrams.from(dailyKcal: Double(goalKcal), split: goalSplit)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                titleRow
                CalendarStrip(
                    isOpen: calendarOpen,
                    weekDays: weekDays,
                    selected: selectedDay,
                    today: todayDay,
                    onSelect: handleDaySelect,
                    onPrev: { shiftWeek(by: -1) },
                    onNext: { shiftWeek(by: 1) }
                )
                .accessibilityElement(children: .contain)
                .accessibilityIdentifier(AccessibilityID.Calories.weekNav)
                dayContent
            }
            .padding(.bottom, 4)
        }
        .scrollBounceBehavior(.basedOnSize)
        .scrollIndicators(.hidden)
        .accessibilityIdentifier(AccessibilityID.Calories.view)
        .overlay(alignment: .bottom) {
            UndoToastOverlay()
                .padding(.bottom, 12)
        }
        .sheet(item: $addingMeal) { meal in
            AddFoodSheet(
                meal: meal,
                uid: uid,
                day: selectedDay,
                libraryFoods: libraryFoods,
                dishes: dishes,
                recentDiary: recentDiary
            )
            .presentationDetents([.large])
        }
        .sheet(item: $editingEntry) { entry in
            EditEntryView(entry: entry, uid: uid)
                .presentationDetents([.large])
        }
        .task(id: selectedDay) {
            await dayViewModel.start(uid: uid, day: selectedDay)
        }
        .onChange(of: selectedDay) { oldDay, newDay in
            slideToTappedDay(from: oldDay, to: newDay)
        }
        .onChange(of: dayViewModel.loadedDay) { _, _ in
            reconcileDisplayedDay()
        }
        .onChange(of: dayViewModel.entries) { _, _ in
            reconcileDisplayedDay()
        }
        .onChange(of: computedGoalKcal) { _, newValue in
            if let newValue {
                Self.logger
                    .info("[Diary] CaloriesView.goalResolved target=\(newValue, privacy: .public) — redaction lifted")
            } else {
                Self.logger
                    .info("[Diary] CaloriesView.goalPending — profile/weight not cached, hero target redacted")
            }
        }
        .onAppear {
            Self.logger
                .info(
                    "[Diary] CaloriesView.appear uid=\(uid, privacy: .private) selectedDay=\(selectedDay.iso, privacy: .public) goal=\(goalPending ? "pending" : "resolved", privacy: .public)"
                )
            if freshlyOnboarded {
                Self.logger.info("[Diary] CaloriesView.freshlyOnboarded — empty day rendered immediately, no skeleton")
                launch.markReady(.today)
                onDiaryReady()
            }
        }
        .onDisappear {
            Self.logger.info("[Diary] CaloriesView.disappear")
        }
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
        .frame(maxWidth: .infinity, alignment: .top)
        .clipped()
    }

    private func dayBody(content: DayContent) -> some View {
        ZStack(alignment: .top) {
            switch content {
            case .loading:
                CaloriesSkeleton()
                    .transition(.opacity)
            case let .loaded(entries):
                CaloriesDayPage(
                    uid: uid,
                    day: displayedDay,
                    entries: entries,
                    dishes: dishes,
                    goalKcal: goalKcal,
                    goalMacros: goalMacros,
                    goalPending: goalPending,
                    onAddToMeal: handleAddTap,
                    onEditEntry: handleEditTap
                )
                .transition(.opacity)
            }
        }
        .animation(AppMotion.ease(duration: AppMotion.Duration.coldDayReveal), value: content.isLoading)
    }

    private var pageTransition: AnyTransition {
        .asymmetric(
            insertion: .move(edge: slideForward ? .trailing : .leading).combined(with: .opacity),
            removal: .move(edge: slideForward ? .leading : .trailing).combined(with: .opacity)
        )
    }

    private func slideToTappedDay(from oldDay: CalendarDay, to newDay: CalendarDay) {
        guard didInitialLoad else { return }
        slideForward = newDay > oldDay
        let cached = entriesByDay[newDay]
        Self.logger
            .info(
                "[Diary] CaloriesView.pageSlide \(oldDay.iso, privacy: .public) → \(newDay.iso, privacy: .public) forward=\(slideForward, privacy: .public) cached=\(cached != nil, privacy: .public)"
            )
        withAnimation(AppMotion.dayPage) {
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
            Self.logger.info("[Diary] CaloriesView.initialLoad reveal day=\(loadedDay.iso, privacy: .public)")
            onDiaryReady()
            withAnimation(AppMotion.ease(duration: AppMotion.Duration.ringDashoffset)) {
                didInitialLoad = true
            }
            return
        }
        guard displayedDay == loadedDay else { return }
        if case .loading = displayedContent {
            Self.logger
                .info(
                    "[Diary] CaloriesView.coldDayReveal day=\(loadedDay.iso, privacy: .public) count=\(dayViewModel.entries.count, privacy: .public)"
                )
        }
        displayedContent = .loaded(dayViewModel.entries)
    }

    private func prefetchCachedDayImages() {
        let urls = FoodImagePrefetcher.imageURLs(from: entriesByDay.values.flatMap(\.self))
        Self.logger.debug("[Diary] CaloriesView.prefetchImages count=\(urls.count, privacy: .public)")
        prefetcher.prefetch(urls: urls)
    }

    private var titleRow: some View {
        HStack(alignment: .center, spacing: 8) {
            titleDisclosureButton
            Spacer(minLength: 0)
            trailingPills
        }
        .padding(.horizontal, 16)
        .padding(.top, 6)
        .padding(.bottom, 8)
    }

    private var titleDisclosureButton: some View {
        Button {
            handleTitleTap()
        } label: {
            HStack(alignment: .center, spacing: 8) {
                titleDateText
                chevronCircle
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(titleAccessibilityLabel)
        .accessibilityIdentifier(AccessibilityID.Calories.titleRow)
    }

    private var titleDateText: some View {
        ZStack(alignment: .leading) {
            Text(titleText)
                .id(displayedDay)
                .transition(titleTransition)
        }
        .font(AppFont.dateTitle)
        .kerning(0.36)
        .foregroundStyle(AppColor.textPrimary)
        .lineLimit(1)
        .truncationMode(.tail)
        .fixedSize(horizontal: true, vertical: false)
        .clipped()
    }

    private var titleTransition: AnyTransition {
        .asymmetric(
            insertion: .offset(x: slideForward ? 30 : -30).combined(with: .opacity),
            removal: .offset(x: slideForward ? -30 : 30).combined(with: .opacity)
        )
    }

    private var titleAccessibilityLabel: String {
        calendarOpen ? "Close calendar" : "Open calendar"
    }

    private func handleTitleTap() {
        let willOpen = !calendarOpen
        Self.logger
            .info("[Diary] CaloriesView.titleRow tap willOpen=\(willOpen, privacy: .public)")
        if willOpen {
            Self.logger
                .info("[Diary] CaloriesView.titleRow snap weekAnchor → selectedDay=\(selectedDay.iso, privacy: .public)")
        }
        withAnimation(AppMotion.ease(duration: AppMotion.Duration.disclosureGrid)) {
            if willOpen {
                weekAnchor = selectedDay
            }
            calendarOpen.toggle()
        }
    }

    private var chevronCircle: some View {
        ZStack {
            Circle()
                .fill(calendarOpen ? AppColor.bgTintStrong : AppColor.bgTint)
                .animation(.easeInOut(duration: 0.2), value: calendarOpen)
            Image(systemName: "chevron.down")
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(AppColor.textSecondary)
                .rotationEffect(.degrees(calendarOpen ? 180 : 0))
                .animation(
                    AppMotion.ease(duration: AppMotion.Duration.chevronRotate),
                    value: calendarOpen
                )
        }
        .frame(width: 28, height: 28)
    }

    private var trailingPills: some View {
        HStack(spacing: 8) {
            if displayedDay != todayDay {
                todayPill
                    .transition(.opacity)
            }
        }
    }

    private var todayPill: some View {
        Button {
            handleJumpToToday()
        } label: {
            Text("Today")
                .font(AppFont.inlineBadge)
                .kerning(-0.08)
                .foregroundStyle(AppColor.textLink)
                .padding(.horizontal, 10)
                .padding(.vertical, 4)
                .background(
                    Capsule()
                        .fill(AppColor.bgTint)
                )
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Jump to today")
    }

    private var titleText: String {
        switch RelativeDayLabel.of(displayedDay, relativeTo: todayDay) {
        case .today: return "Today"
        case .yesterday: return "Yesterday"
        case .tomorrow: return "Tomorrow"
        case nil: break
        }
        let formatter = DateFormatter()
        formatter.calendar = AppCalendar.shared
        formatter.locale = .current
        formatter.timeZone = .current
        formatter.dateFormat = "EEE, d MMMM"
        let cal = AppCalendar.shared
        let comps = DateComponents(
            year: displayedDay.year,
            month: displayedDay.month,
            day: displayedDay.day
        )
        if let date = cal.date(from: comps) {
            return formatter.string(from: date)
        }
        return displayedDay.iso
    }

    private func handleDaySelect(_ day: CalendarDay) {
        Self.logger
            .info("[Diary] CaloriesView.daySelect day=\(day.iso, privacy: .public)")
        guard day != selectedDay else {
            withAnimation(AppMotion.ease(duration: AppMotion.Duration.disclosureGrid)) {
                calendarOpen = false
            }
            return
        }
        weekAnchor = day
        selectedDay = day
    }

    private func shiftWeek(by weeks: Int) {
        Self.logger
            .info("[Diary] CaloriesView.shiftWeek weeks=\(weeks, privacy: .public)")
        guard let shifted = CaloriesView.shiftedDate(from: weekAnchor, byWeeks: weeks) else {
            return
        }
        weekAnchor = CalendarDay(date: shifted, timeZone: .current)
    }

    private static func shiftedDate(from anchor: CalendarDay, byWeeks weeks: Int) -> Date? {
        let cal = AppCalendar.shared
        let comps = DateComponents(year: anchor.year, month: anchor.month, day: anchor.day)
        guard let anchorDate = cal.date(from: comps) else { return nil }
        return cal.date(byAdding: .weekOfYear, value: weeks, to: anchorDate)
    }

    private func handleJumpToToday() {
        let target = CalendarDay.today()
        Self.logger
            .info(
                "[Diary] CaloriesView.jumpToToday selectedDay=\(selectedDay.iso, privacy: .public) → \(target.iso, privacy: .public) wasOpen=\(calendarOpen, privacy: .public)"
            )
        var snapTxn = Transaction()
        snapTxn.disablesAnimations = true
        withTransaction(snapTxn) {
            weekAnchor = target
        }
        selectedDay = target
    }

    private func handleAddTap(_ meal: Meal) {
        Self.logger
            .info("[Diary] CaloriesView.addTap meal=\(meal.rawValue, privacy: .public) day=\(selectedDay.iso, privacy: .public)")
        addingMeal = meal
    }

    private func handleEditTap(_ entry: DiaryEntry) {
        Self.logger
            .info("[Diary] CaloriesView.editTap id=\(entry.id ?? "—", privacy: .private) meal=\(entry.meal.rawValue, privacy: .public)")
        editingEntry = entry
    }

    private static func mondayWeek(containing day: CalendarDay) -> [CalendarDay] {
        let cal = AppCalendar.shared
        let comps = DateComponents(year: day.year, month: day.month, day: day.day)
        guard let date = cal.date(from: comps) else { return [] }
        let weekday = cal.component(.weekday, from: date)
        let offsetFromMonday = (weekday + 5) % 7
        guard let monday = cal.date(byAdding: .day, value: -offsetFromMonday, to: date) else {
            return []
        }
        return (0..<7).compactMap { offset in
            cal.date(byAdding: .day, value: offset, to: monday).map {
                CalendarDay(date: $0, timeZone: .current)
            }
        }
    }
}
