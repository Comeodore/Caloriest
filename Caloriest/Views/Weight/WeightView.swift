import FirebaseFirestore
import SwiftUI

struct WeightView: View {

    private struct Frame {
        let samples: [WeightSample]
        let visible: [WeightSample]
        let latest: WeightSample?
        let targetKg: Double?
        let progress: WeightProgress
        let plot: WeightChartCard.Plot
    }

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
    private static let saveRevealAnimation: Animation = AppMotion
        .ease(duration: AppMotion.Duration.weightRangeSwitch)
        .delay(AppMotion.Duration.weightSaveReveal)
    private static let ctaHeight: CGFloat = 52
    private static let disabledOpacity: Double = 0.5
    private static let weightsQueryLimit: Int = 2000

    let uid: String
    var prewarm: Bool = false

    @Environment(\.scenePhase) private var scenePhase
    @Environment(NotificationRouter.self) private var notifications
    @Environment(LaunchCoordinator.self) private var launch
    @Environment(DayClock.self) private var dayClock
    @FirestoreQuery private var weights: [WeightEntry]
    @FirestoreQuery private var profiles: [PrivateProfile]
    @AppStorage(WeighInReminder.storageKey) private var reminder: WeighInReminder = .default

    @State private var range: WeightRange = .month
    @State private var logging: Bool = false
    @State private var pendingWeighInLog: Bool = false
    @State private var pendingLogDeadlinePassed: Bool = false
    @State private var editingReminder: Bool = false
    @State private var reminderDetent: PresentationDetent = reminderCompactDetent
    @State private var authorized: Bool = true

    private let scheduler = WeighInReminderScheduler()

    init(uid: String, prewarm: Bool = false) {
        self.uid = uid
        self.prewarm = prewarm
        self._weights = FirestoreQuery(
            collectionPath: "users/\(uid)/weights",
            predicates: [
                .order(by: "updatedAt", descending: true),
                .limit(to: Self.weightsQueryLimit)
            ],
            decodingFailureStrategy: .ignore
        )
        self._profiles = FirestoreQuery(collectionPath: "users/\(uid)/private", decodingFailureStrategy: .ignore)
    }

    var body: some View {
        let frame = makeFrame()
        return ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                if queriesResolved {
                    trackedContent(frame)
                        .animation(Self.saveRevealAnimation, value: frame.latest)
                        .animation(
                            AppMotion.ease(duration: AppMotion.Duration.disclosureGrid),
                            value: frame.progress.target == .reached
                        )
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.bottom, 46)
        }
        .scrollIndicators(.hidden)
        .scrollBounceBehavior(.basedOnSize, axes: .vertical)
        .tabHeader("Weight") {
            ToolbarItem(placement: .topBarTrailing) {
                Button(
                    "Weigh-in reminder",
                    systemImage: remindersDeliver ? "bell.fill" : "bell",
                    action: handleReminderTap
                )
            }
        }
        .sheet(isPresented: $logging) { logSheet(frame.latest?.kg) }
        .sheet(isPresented: $editingReminder, onDismiss: handleReminderSheetDismiss) { reminderSheet }
        .task { await refreshAuthorization() }
        .task(id: pendingWeighInLog) { await runPendingLogDeadline() }
        .onAppear { consumeWeighInRequest() }
        .onChange(of: notifications.weighInRequested) { _, _ in consumeWeighInRequest() }
        .onChange(of: launch.overlayDismissed) { _, _ in presentPendingLogIfReady() }
        .onChange(of: weights.isEmpty) { _, _ in presentPendingLogIfReady() }
        .onChange(of: scenePhase) { _, phase in handleScenePhase(phase) }
        .onChange(of: reminder) { _, _ in handleReminderShapeChange() }
        .onChange(of: loggedToday) { _, _ in handleLoggedTodayChange() }
    }

    private func trackedContent(_ frame: Frame) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            statsBlock(frame)
                .padding(.horizontal, 16)
                .padding(.top, 4)

            if let profile = profiles.first, let latest = frame.latest {
                TargetReachedCard(uid: uid, profile: profile, weightKg: latest.kg)
                    .padding(.horizontal, 16)
                    .padding(.top, 14)
            }

            rangePicker(frame)
                .padding(.horizontal, 16)
                .padding(.top, 18)

            WeightChartCard(
                plot: frame.plot,
                plotHeight: frame.progress.target == .reached
                    ? WeightChartCard.compactHeight
                    : WeightChartCard.regularHeight
            )
            .padding(.horizontal, 16)
            .padding(.top, 12)

            logButton
                .padding(.horizontal, 16)
                .padding(.top, 18)
        }
    }

    private var loggedToday: Bool {
        weights.contains { $0.id == dayClock.today.iso }
    }

    private var queriesResolved: Bool {
        !profiles.isEmpty || !weights.isEmpty
    }

    private func consumeWeighInRequest() {
        guard !prewarm, notifications.weighInRequested else { return }
        notifications.clearWeighIn()
        editingReminder = false
        pendingLogDeadlinePassed = false
        pendingWeighInLog = true
        presentPendingLogIfReady()
    }

    private func presentPendingLogIfReady() {
        guard pendingWeighInLog, launch.overlayDismissed else { return }
        guard !weights.isEmpty || pendingLogDeadlinePassed else { return }
        pendingWeighInLog = false
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(AppMotion.Duration.weighInRoutePresent))
            logging = true
        }
    }

    private func runPendingLogDeadline() async {
        guard pendingWeighInLog else { return }
        try? await Task.sleep(for: .seconds(AppMotion.Duration.weighInRouteDataDeadline))
        guard pendingWeighInLog else { return }
        pendingLogDeadlinePassed = true
        presentPendingLogIfReady()
    }

    private var remindersDeliver: Bool {
        reminder.enabled && authorized
    }

    @ViewBuilder
    private func statsBlock(_ frame: Frame) -> some View {
        if let latest = frame.latest {
            VStack(alignment: .leading, spacing: 3) {
                Text("CURRENT")
                    .font(AppFont.chipLabel)
                    .kerning(0.4)
                    .foregroundStyle(AppColor.textSecondary)
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    AnimatedNumber(
                        value: latest.kg,
                        animation: AppMotion.countTween.delay(AppMotion.Duration.weightSaveReveal),
                        font: AppFont.heroRemaining,
                        color: AppColor.textPrimary,
                        kerning: -0.6
                    ) { Quantity.number($0) }
                    Text("kg")
                        .font(AppFont.unitLabel)
                        .foregroundStyle(AppColor.textSecondary)
                    Spacer(minLength: 12)
                    if let deltaText = deltaText(frame) {
                        Text(deltaText)
                            .font(AppFont.footnote)
                            .foregroundStyle(AppColor.textSecondary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                            .contentTransition(.opacity)
                    }
                }
                Text(dayCaption(latest.day))
                    .font(AppFont.footnote)
                    .foregroundStyle(AppColor.textSecondary)
                ForEach([targetText(frame), arrivalText(frame)].compactMap(\.self), id: \.self) { line in
                    Text(line)
                        .font(AppFont.footnote)
                        .foregroundStyle(AppColor.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func rangePicker(_ frame: Frame) -> some View {
        SegmentedControl(
            WeightRange.allCases.map { (value: $0, label: $0.title) },
            selection: rangeBinding,
            labelKerning: -0.08
        )
        .disabled(frame.samples.isEmpty)
        .opacity(frame.samples.isEmpty ? Self.disabledOpacity : 1)
    }

    private var logButton: some View {
        Button(action: handleLogTap) {
            Text("Log weight")
                .font(AppFont.headline)
                .kerning(-0.43)
                .foregroundStyle(AppColor.textOnAccent)
                .frame(maxWidth: .infinity)
                .frame(height: Self.ctaHeight)
                .background(Capsule(style: .continuous).fill(AppColor.accentCta))
                .contentShape(Capsule(style: .continuous))
        }
        .buttonStyle(WeightCtaPressStyle())
    }

    private func logSheet(_ latestKg: Double?) -> some View {
        WeightLogSheet(uid: uid, viewModel: WeightLogViewModel(initialKg: latestKg))
            .presentationDetents([.height(Self.logSheetHeight)])
    }

    private var reminderSheet: some View {
        WeightReminderSheet(reminder: $reminder, loggedToday: loggedToday, scheduler: scheduler)
            .presentationDetents(Self.reminderDetents, selection: $reminderDetent)
    }

    private var rangeBinding: Binding<WeightRange> {
        Binding(
            get: { range },
            set: { newRange in
                withAnimation(AppMotion.ease(duration: AppMotion.Duration.weightRangeSwitch)) {
                    range = newRange
                }
            }
        )
    }

    private func handleLogTap() {
        logging = true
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
            .compactMap { entry -> WeightSample? in
                guard let id = entry.id, let day = CalendarDay(iso: id), entry.kg > 0 else { return nil }
                return WeightSample(day: day, kg: entry.kg, calendar: calendar)
            }
            .sorted { $0.day < $1.day }
        let visible = range.visible(in: samples, now: now)
        let profile = profiles.first
        let latest = samples.last
        let targetKg = profile?.goal == .maintain ? nil : profile?.targetKg
        return Frame(
            samples: samples,
            visible: visible,
            latest: latest,
            targetKg: targetKg,
            progress: WeightProgress.make(
                visible: visible,
                currentKg: latest?.kg,
                goal: profile?.goal,
                targetKg: profile?.targetKg
            ),
            plot: WeightChartCard.Plot.make(
                samples: samples,
                visible: visible,
                range: range,
                targetKg: targetKg,
                now: now
            )
        )
    }

    private func deltaText(_ frame: Frame) -> String? {
        guard let delta = frame.progress.deltaKg, let first = frame.visible.first else { return nil }
        let now = dayClock.today.date() ?? AppClock.now()
        let since = range.isCovered(from: first.date, now: now)
            ? nil
            : AppCalendar.formatted(first.day, format: dateFormat(for: first.day))
        guard Quantity.number(abs(delta)) != Quantity.number(0) else {
            return since.map { String(localized: "No change since \($0)") } ?? range.noChangeText
        }
        let change = (delta > 0 ? "+" : "−") + Quantity.kilograms(abs(delta))
        return since.map { String(localized: "\(change) since \($0)") } ?? range.changeText(change)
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

    private func arrivalText(_ frame: Frame) -> String? {
        guard case .toGo = frame.progress.target else { return nil }
        return profiles.first?
            .forecast(weightKg: frame.latest?.kg, on: dayClock.today)?
            .arrivalMonth(from: dayClock.today)
            .map { String(localized: "With your daily target, around \($0)") }
    }

    private func dayCaption(_ day: CalendarDay) -> String {
        day.title(relativeTo: dayClock.today, format: dateFormat(for: day))
    }

    private func dateFormat(for day: CalendarDay) -> String {
        day.year == dayClock.today.year ? "d MMM" : "d MMM yyyy"
    }
}

private struct WeightCtaPressStyle: ButtonStyle {

    private static let pressDuration: Double = 0.14
    private static let pressedOpacity: Double = 0.88
    private static let pressedScale: CGFloat = 0.985

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .pressTransform(
                isPressed: configuration.isPressed,
                restingOpacity: 1.0,
                pressedOpacity: Self.pressedOpacity,
                pressedScale: Self.pressedScale,
                duration: Self.pressDuration
            )
    }
}
