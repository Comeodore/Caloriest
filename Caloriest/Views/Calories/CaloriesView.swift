import CaloriestShared
import OSLog
import SwiftUI

struct CaloriesView: View {

    private static let logger: Logger = .caloriest(.diary)

    let uid: String

    @State private var selectedDay: CalendarDay = .today()
    @State private var weekAnchor: CalendarDay = .today()
    @State private var calendarOpen: Bool = false
    @State private var addingMeal: Meal?
    @State private var titleTapCount: Int = 0
    @State private var addTapCount: Int = 0
    @State private var dayViewModel = CaloriesDayViewModel()
    @State private var didInitialLoad: Bool = false
    @State private var displayedDay: CalendarDay = .today()
    @State private var displayedEntries: [DiaryEntry] = []
    @State private var slideForward: Bool = true

    private var todayDay: CalendarDay {
        .today()
    }

    private var weekDays: [CalendarDay] {
        CaloriesView.mondayWeek(containing: weekAnchor)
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
        .sensoryFeedback(.impact(weight: .light), trigger: titleTapCount)
        .sensoryFeedback(.impact(weight: .medium), trigger: addTapCount)
        .sheet(item: $addingMeal) { meal in
            AddFoodSheet(meal: meal, uid: uid)
                .presentationDetents([.large])
        }
        .task(id: selectedDay) {
            await dayViewModel.start(uid: uid, day: selectedDay)
        }
        .onChange(of: dayViewModel.phase) { _, _ in
            reconcileDisplayedDay()
        }
        .onChange(of: dayViewModel.entries) { _, _ in
            reconcileDisplayedDay()
        }
        .onAppear {
            Self.logger
                .info("[Diary] CaloriesView.appear uid=\(uid, privacy: .private) selectedDay=\(selectedDay.iso, privacy: .public)")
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
            CaloriesDayPage(
                uid: uid,
                day: displayedDay,
                entries: displayedEntries,
                onAddToMeal: handleAddTap
            )
            .id(displayedDay)
            .transition(pageTransition)
        }
        .frame(maxWidth: .infinity, alignment: .top)
        .clipped()
    }

    private var pageTransition: AnyTransition {
        .asymmetric(
            insertion: .move(edge: slideForward ? .trailing : .leading),
            removal: .move(edge: slideForward ? .leading : .trailing)
        )
    }

    private func reconcileDisplayedDay() {
        guard dayViewModel.loadedDay == selectedDay else { return }
        if !didInitialLoad {
            displayedDay = selectedDay
            displayedEntries = dayViewModel.entries
            Self.logger.info("[Diary] CaloriesView.initialLoad reveal day=\(selectedDay.iso, privacy: .public)")
            withAnimation(AppMotion.ease(duration: AppMotion.Duration.ringDashoffset)) {
                didInitialLoad = true
            }
            return
        }
        if displayedDay == selectedDay {
            displayedEntries = dayViewModel.entries
            return
        }
        slideForward = selectedDay > displayedDay
        Self.logger
            .info(
                "[Diary] CaloriesView.pageSlide \(displayedDay.iso, privacy: .public) → \(selectedDay.iso, privacy: .public) forward=\(slideForward, privacy: .public)"
            )
        withAnimation(AppMotion.standard(duration: AppMotion.Duration.dayPageSlide)) {
            displayedDay = selectedDay
            displayedEntries = dayViewModel.entries
        }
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
                Text(titleText)
                    .font(AppFont.dateTitle)
                    .kerning(0.36)
                    .foregroundStyle(AppColor.textPrimary)
                    .lineLimit(1)
                    .truncationMode(.tail)
                    .contentTransition(.opacity)
                chevronCircle
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(titleAccessibilityLabel)
        .accessibilityIdentifier(AccessibilityID.Calories.titleRow)
    }

    private var titleAccessibilityLabel: String {
        calendarOpen ? "Close calendar" : "Open calendar"
    }

    private func handleTitleTap() {
        titleTapCount &+= 1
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
            ChevronDownIcon(size: 13, color: AppColor.textSecondary)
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
            if selectedDay != todayDay {
                todayPill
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
        if selectedDay == todayDay {
            return "Today"
        }
        let formatter = DateFormatter()
        formatter.calendar = AppCalendar.shared
        formatter.locale = .current
        formatter.timeZone = .current
        formatter.dateFormat = "EEE, d MMMM"
        let cal = AppCalendar.shared
        let comps = DateComponents(
            year: selectedDay.year,
            month: selectedDay.month,
            day: selectedDay.day
        )
        if let date = cal.date(from: comps) {
            return formatter.string(from: date)
        }
        return selectedDay.iso
    }

    private func handleDaySelect(_ day: CalendarDay) {
        Self.logger
            .info("[Diary] CaloriesView.daySelect day=\(day.iso, privacy: .public)")
        selectedDay = day
        weekAnchor = day
        if calendarOpen {
            withAnimation(AppMotion.ease(duration: AppMotion.Duration.disclosureGrid)) {
                calendarOpen = false
            }
        }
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
        if calendarOpen {
            withAnimation(AppMotion.ease(duration: AppMotion.Duration.disclosureGrid)) {
                calendarOpen = false
            }
        }
    }

    private func handleAddTap(_ meal: Meal) {
        Self.logger
            .info("[Diary] CaloriesView.addTap meal=\(meal.rawValue, privacy: .public) day=\(selectedDay.iso, privacy: .public)")
        addTapCount &+= 1
        addingMeal = meal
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
