import SwiftUI

struct WeightView: View {

    private struct Frame {
        let samples: [DaySample]
        let visible: [DaySample]
        let latest: DaySample?
        let targetKg: Double?
        let progress: WeightProgress
        let journey: WeightJourney?
        let plot: TrendChartCard.Plot
    }

    private static let emptyStateShare: CGFloat = 0.6
    private static let logSheetHeight: CGFloat = 320
    private static let reminderOffSheetHeight: CGFloat = 220
    private static let reminderScheduleSheetHeight: CGFloat = 544
    private static let reminderScheduleTallSheetHeight: CGFloat = 596
    private static let reminderCompactDetent: PresentationDetent = .height(reminderOffSheetHeight)
    private static let reminderScheduleDetent: PresentationDetent = .height(reminderScheduleSheetHeight)
    private static let reminderScheduleTallDetent: PresentationDetent = .height(reminderScheduleTallSheetHeight)
    private static let reminderDetents: Set<PresentationDetent> = [
        reminderCompactDetent,
        reminderScheduleDetent,
        reminderScheduleTallDetent
    ]

    let uid: String
    var prewarm: Bool = false

    @Environment(\.scenePhase) private var scenePhase
    @Environment(NotificationRouter.self) private var notifications
    @Environment(LaunchCoordinator.self) private var launch
    @Environment(DayClock.self) private var dayClock
    @Stored(.weights) private var weights: [WeightEntry]
    @Stored(.profile) private var profile: PrivateProfile?
    @AppStorage(WeighInReminder.storageKey) private var reminder: WeighInReminder = .default

    @State private var range: TrendRange = .month
    @State private var isHistoryOpen: Bool = false
    @State private var route = WeighInRouteCoordinator()
    @State private var editingReminder: Bool = false
    @State private var reminderDetent: PresentationDetent = reminderCompactDetent
    @State private var authorized: Bool = true
    @State private var measurementDeletions = MeasurementsDeletionCoordinator()

    private let scheduler = WeighInReminderScheduler()

    init(uid: String, prewarm: Bool = false) {
        self.uid = uid
        self.prewarm = prewarm
    }

    var body: some View {
        let frame = makeFrame()
        return ScrollView {
            if queriesResolved {
                VStack(alignment: .leading, spacing: 0) {
                    if frame.samples.isEmpty {
                        emptyState
                            .containerRelativeFrame(.vertical) { height, _ in height * Self.emptyStateShare }
                    } else {
                        trackedContent(frame)
                    }
                    MeasurementsSection(
                        uid: uid,
                        deletions: measurementDeletions,
                        openedDay: $route.openedMeasurementsDay,
                        openedKind: $route.openedMeasurement,
                        isSheetOpen: $route.isMeasuring
                    )
                    .padding(.horizontal, 16)
                }
                .animation(AppMotion.saveReveal, value: frame.latest)
                .animation(
                    AppMotion.ease(duration: AppMotion.Duration.disclosureGrid),
                    value: frame.progress.target == .reached
                )
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.bottom, 46)
            }
        }
        .scrollIndicators(.hidden)
        .tabHeader("Weight") {
            ToolbarItemGroup(placement: .topBarTrailing) {
                Button(
                    "Weigh-in reminder",
                    systemImage: remindersDeliver ? "bell.fill" : "bell",
                    action: handleReminderTap
                )
                Button("Log weight", systemImage: "plus", action: logWeight)
            }
        }
        .overlay(alignment: .bottom) {
            UndoToastOverlay(
                id: measurementDeletions.visibleToast?.id,
                name: measurementDeletions.visibleToast?.name ?? ""
            ) {
                measurementDeletions.visibleToast.map { measurementDeletions.undo(recordId: $0.itemId) }
            }
            .padding(.bottom, 12)
        }
        .sheetAfterPrevious(item: $route.weighIn) { weighIn in
            WeightLogSheet(uid: uid, viewModel: weighIn.value)
                .presentationDetents([.height(Self.logSheetHeight)])
        }
        .sheet(isPresented: $editingReminder, onDismiss: handleReminderSheetDismiss) { reminderSheet }
        .task { await refreshAuthorization() }
        .task(id: route.isRequested) {
            await route.passDeadline()
            openRequestedLog()
        }
        .onAppear { consumeWeighInRequest() }
        .onChange(of: notifications.weighInRequested) { _, _ in consumeWeighInRequest() }
        .onChange(of: launch.overlayDismissed) { _, _ in openRequestedLog() }
        .onChange(of: weights.isEmpty) { _, _ in openRequestedLog() }
        .onChange(of: route.isMeasuring) { _, _ in openRequestedLog() }
        .onChange(of: scenePhase) { _, phase in handleScenePhase(phase) }
        .onChange(of: reminder) { _, _ in handleReminderShapeChange() }
        .onChange(of: loggedToday) { _, _ in handleLoggedTodayChange() }
    }

    private func trackedContent(_ frame: Frame) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            if let latest = frame.latest {
                TrendHeader(
                    latest: latest,
                    first: frame.visible.first,
                    change: frame.progress.deltaKg,
                    range: range,
                    unit: .kilograms,
                    today: dayClock.today,
                    note: frame.journey == nil ? targetText(frame) : nil
                )
                .padding(.horizontal, 16)
                .padding(.top, 4)
            }

            if let profile, let latest = frame.latest {
                TargetReachedCard(uid: uid, profile: profile, weightKg: latest.value)
                    .padding(.horizontal, 16)
                    .padding(.top, 14)
            }

            if let journey = frame.journey, case let .toGo(remainingKg) = frame.progress.target {
                WeightJourneyCard(journey: journey, remainingKg: remainingKg)
                    .padding(.horizontal, 16)
                    .padding(.top, 16)
                    .transition(.opacity)
            }

            TrendRangePicker(range: $range)
                .padding(.horizontal, 16)
                .padding(.top, 18)

            TrendChartCard(
                plot: frame.plot,
                unit: .kilograms,
                plotHeight: frame.progress.target == .reached
                    ? TrendChartCard.compactHeight
                    : TrendChartCard.regularHeight,
                onlyEntryHint: "Weigh in for a few days to see a trend"
            )
            .padding(.horizontal, 16)
            .padding(.top, 12)

            if frame.samples.count > 1 {
                CollapsibleSection(title: "History", isOpen: $isHistoryOpen) {
                    ValueHistoryList(samples: frame.samples, unit: .kilograms, today: dayClock.today, onEdit: route.edit)
                }
                .padding(.horizontal, 16)
            }
        }
    }

    private var loggedToday: Bool {
        weights.contains { $0.id == dayClock.today.iso }
    }

    private var queriesResolved: Bool {
        profile != nil || !weights.isEmpty
    }

    private func consumeWeighInRequest() {
        guard !prewarm, notifications.weighInRequested else { return }
        notifications.clearWeighIn()
        editingReminder = false
        route.request()
        openRequestedLog()
    }

    private func openRequestedLog() {
        Task {
            await route.openRequested(isAppShown: launch.overlayDismissed) { makeFrame().latest?.value }
        }
    }

    private var remindersDeliver: Bool {
        reminder.enabled && authorized
    }

    private var emptyState: some View {
        ContentUnavailableView {
            Label("No weight logged yet", systemImage: "figure")
        } description: {
            Text("Log today's weight to start your trend.")
        } actions: {
            Button(action: logWeight) {
                MainButtonLabel(title: String(localized: "Log weight"), systemImage: "plus")
            }
            .buttonStyle(.mainCompact)
        }
    }

    private var reminderSheet: some View {
        WeightReminderSheet(reminder: $reminder, loggedToday: loggedToday, scheduler: scheduler)
            .presentationDetents(Self.reminderDetents, selection: $reminderDetent)
    }

    private func logWeight() {
        route.log(latestKg: makeFrame().latest?.value)
    }

    private func handleReminderTap() {
        reminderDetent = Self.reminderDetent(for: reminder)
        editingReminder = true
    }

    private func handleReminderShapeChange() {
        let desired = Self.reminderDetent(for: reminder)
        guard reminderDetent != desired else { return }
        withAnimation(AppMotion.ease(duration: AppMotion.Duration.disclosureGrid)) {
            reminderDetent = desired
        }
    }

    private static func reminderDetent(for reminder: WeighInReminder) -> PresentationDetent {
        guard reminder.enabled else { return reminderCompactDetent }
        switch reminder.cadence.frequency {
        case .daily, .monthly: return reminderScheduleDetent
        case .weekly, .custom: return reminderScheduleTallDetent
        }
    }

    private func handleReminderSheetDismiss() {
        let committed = reminder
        Task {
            await scheduler.sync(committed, loggedToday: loggedToday)
            await refreshAuthorization()
        }
    }

    private func handleLoggedTodayChange() {
        guard !prewarm, !editingReminder else { return }
        Task { await scheduler.sync(.stored(), loggedToday: loggedToday) }
    }

    private func handleScenePhase(_ phase: ScenePhase) {
        guard phase == .active else { return }
        Task { await refreshAuthorization() }
    }

    private func refreshAuthorization() async {
        guard !prewarm else { return }
        authorized = await scheduler.authorizationStatus() == .authorized
    }

    private func makeFrame() -> Frame {
        let calendar = AppCalendar.shared
        let now = dayClock.today.date(in: calendar) ?? AppClock.now()
        let samples = weights
            .compactMap { entry -> DaySample? in
                guard let id = entry.id, let day = CalendarDay(iso: id), entry.kg > 0 else { return nil }
                return DaySample(day: day, value: entry.kg, calendar: calendar)
            }
            .sorted { $0.day < $1.day }
        let visible = range.visible(in: samples, now: now)
        let latest = samples.last
        let targetKg = profile?.goal == .maintain ? nil : profile?.targetKg
        return Frame(
            samples: samples,
            visible: visible,
            latest: latest,
            targetKg: targetKg,
            progress: WeightProgress.make(
                visible: visible,
                currentKg: latest?.value,
                goal: profile?.goal,
                targetKg: profile?.targetKg
            ),
            journey: WeightJourney(
                startKg: samples.first?.value,
                currentKg: latest?.value,
                goal: profile?.goal,
                targetKg: profile?.targetKg
            ),
            plot: TrendChartCard.Plot.make(
                samples: samples,
                visible: visible,
                range: range,
                target: targetKg,
                now: now
            )
        )
    }

    private func targetText(_ frame: Frame) -> String? {
        switch frame.progress.target {
        case .unset, .reached:
            return nil
        case let .toGo(kg):
            guard let target = frame.targetKg else { return nil }
            return String(localized: "Target \(Quantity.kilograms(target)), \(Quantity.kilograms(kg)) to go")
        }
    }
}
