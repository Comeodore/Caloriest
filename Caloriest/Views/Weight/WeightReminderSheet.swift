import SwiftUI
import UIKit
import UserNotifications

struct WeightReminderSheet: View {

    private static let countFieldTemplate = "88"
    private static let rowVerticalPadding: CGFloat = 12
    private static let controlHitSide: CGFloat = 44
    private static let countFieldInset: CGFloat = 9

    private static let weekdayOrder: [Int] = {
        let first = AppCalendar.shared.firstWeekday
        return (0..<7).map { ((first - 1 + $0) % 7) + 1 }
    }()

    private static let weekdaySymbols: [String] = {
        let formatter = DateFormatter()
        formatter.calendar = AppCalendar.shared
        formatter.locale = .current
        return formatter.weekdaySymbols ?? []
    }()

    @Binding var reminder: WeighInReminder
    @Binding var detent: PresentationDetent

    let scheduler: WeighInReminderScheduler

    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase

    @State private var status: UNAuthorizationStatus?
    @State private var countText: String
    @State private var countFocused: Bool = false
    @State private var timeExpanded: Bool = false

    init(
        reminder: Binding<WeighInReminder>,
        detent: Binding<PresentationDetent>,
        scheduler: WeighInReminderScheduler = WeighInReminderScheduler()
    ) {
        self._reminder = reminder
        self._detent = detent
        self.scheduler = scheduler
        self._countText = State(initialValue: String(reminder.wrappedValue.cadence.customCount ?? 1))
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    toggleCard
                    if reminder.enabled {
                        scheduleCard
                        if blocked {
                            deniedCard
                        } else {
                            captionText
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 10)
                .padding(.bottom, 40)
            }
            .scrollIndicators(.hidden)
            .scrollDismissesKeyboard(.interactively)
            .simultaneousGesture(TapGesture().onEnded { if countFocused { dismissKeyboard() } })
            .background(SheetBackground().ignoresSafeArea())
            .navigationTitle("Weigh-in reminder")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { toolbarContent }
        }
        .task { await refreshStatus() }
        .onChange(of: scenePhase) { _, phase in handleScenePhase(phase) }
        .onChange(of: reminder.enabled) { _, _ in collapseTimeWheel() }
    }

    private func collapseTimeWheel() {
        guard timeExpanded else { return }
        timeExpanded = false
    }

    @ToolbarContentBuilder
    private var toolbarContent: some ToolbarContent {
        ToolbarItem(placement: .confirmationAction) {
            Button("Done") { handleDone() }
                .fontWeight(.semibold)
        }
    }

    private var toggleCard: some View {
        GlassSurface(radius: Radius.listGroupCard, padding: 0) {
            Toggle(isOn: enabledBinding) {
                Text("Remind me to weigh in")
                    .font(AppFont.headline)
                    .kerning(-0.43)
                    .foregroundStyle(AppColor.textPrimary)
            }
            .tint(AppColor.accentSystem)
            .padding(.horizontal, 16)
            .padding(.vertical, Self.rowVerticalPadding)
        }
    }

    private var scheduleCard: some View {
        GlassSurface(radius: Radius.listGroupCard, padding: 0) {
            VStack(alignment: .leading, spacing: 0) {
                frequencyRow
                    .hairlineBelow(true)
                if reminder.cadence.frequency == .weekly {
                    weekdayRow
                        .hairlineBelow(true)
                }
                if reminder.cadence.frequency == .custom {
                    customRow
                        .hairlineBelow(true)
                }
                timeRow
            }
        }
    }

    private var frequencyRow: some View {
        VStack(alignment: .leading, spacing: 8) {
            rowLabel("Frequency")
            SegmentedControl(
                WeighInReminder.Frequency.allCases.map { (value: $0, label: $0.title) },
                selection: frequencyBinding,
                labelKerning: -0.08,
                showsDividers: true
            )
        }
        .padding(.horizontal, 16)
        .padding(.vertical, Self.rowVerticalPadding)
    }

    private var weekdayRow: some View {
        HStack(spacing: 8) {
            rowLabel("Day")
            Spacer(minLength: 8)
            Menu {
                Picker("Day", selection: weekdayBinding) {
                    ForEach(Self.weekdayOrder, id: \.self) { weekday in
                        Text(Self.weekdayName(weekday)).tag(weekday)
                    }
                }
                .pickerStyle(.inline)
            } label: {
                menuLabel(Self.weekdayName(selectedWeekday))
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 4)
    }

    private var customRow: some View {
        HStack(spacing: 8) {
            rowLabel("Every")
            Spacer(minLength: 8)
            countField
            Menu {
                Picker("Unit", selection: unitBinding) {
                    ForEach(WeighInReminder.CustomUnit.allCases) { unit in
                        Text(unit.title(count: clampedCount)).tag(unit)
                    }
                }
                .pickerStyle(.inline)
            } label: {
                menuLabel(selectedUnit.title(count: clampedCount))
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 4)
    }

    private var countField: some View {
        NumericTextField(
            text: $countText,
            isFocused: $countFocused,
            maxIntDigits: 2,
            precision: 0,
            font: AppUIFont.gramsChip,
            textColor: UIColor(AppColor.textPrimary),
            tintColor: UIColor(AppColor.accentSystem),
            width: countFieldWidth,
            alignment: .center,
            placeholder: "1",
            contentInsets: UIEdgeInsets(
                top: Self.countFieldInset,
                left: 8,
                bottom: Self.countFieldInset,
                right: 8
            ),
            onChange: { _ in },
            onCommit: { applyCount() }
        )
        .frame(width: countFieldWidth)
        .background(
            RoundedRectangle(cornerRadius: Radius.recipeGramsChip, style: .continuous)
                .fill(AppColor.bgTint)
        )
        .frame(minWidth: Self.controlHitSide, minHeight: Self.controlHitSide)
        .contentShape(Rectangle())
        .onTapGesture { countFocused = true }
    }

    private var timeRow: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                rowLabel("Time")
                Spacer(minLength: 8)
                Button(action: handleTimeTap) {
                    Text(Self.timeLabel(timeBinding.wrappedValue))
                        .font(AppFont.headline)
                        .foregroundStyle(timeExpanded ? AppColor.accentSystem : AppColor.textPrimary)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(
                            RoundedRectangle(cornerRadius: Radius.recipeGramsChip, style: .continuous)
                                .fill(AppColor.bgTint)
                        )
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            if timeExpanded {
                DatePicker("", selection: timeBinding, displayedComponents: .hourAndMinute)
                    .datePickerStyle(.wheel)
                    .labelsHidden()
                    .frame(maxWidth: .infinity)
            }
        }
    }

    private func handleTimeTap() {
        withAnimation(AppMotion.ease(duration: AppMotion.Duration.disclosureGrid)) {
            timeExpanded.toggle()
            detent = timeExpanded ? .large : .medium
        }
    }

    private var captionText: some View {
        Text(caption)
            .font(AppFont.footnote)
            .foregroundStyle(AppColor.textSecondary)
            .padding(.horizontal, 4)
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var deniedCard: some View {
        GlassSurface(radius: Radius.listGroupCard, padding: 0) {
            VStack(alignment: .leading, spacing: 8) {
                Text("Notifications are turned off for Caloriest, so reminders can't be delivered.")
                    .font(AppFont.footnote)
                    .foregroundStyle(AppColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                Button("Open Settings", action: handleOpenSettings)
                    .font(AppFont.headline)
                    .foregroundStyle(AppColor.textLink)
                    .buttonStyle(.plain)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, Self.rowVerticalPadding)
        }
    }

    private var blocked: Bool {
        status == .denied
    }

    private var selectedWeekday: Int {
        reminder.cadence.weekday ?? WeighInSchedule.weekday(of: .today())
    }

    private var selectedUnit: WeighInReminder.CustomUnit {
        reminder.cadence.customUnit ?? .days
    }

    private var caption: String {
        guard let next = WeighInSchedule.nextFireDate(of: reminder) else {
            return "No upcoming reminder."
        }
        let day = next.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated))
        return "Next reminder: \(day) at \(Self.timeLabel(next))"
    }

    private var enabledBinding: Binding<Bool> {
        Binding(
            get: { reminder.enabled },
            set: { handleToggle($0) }
        )
    }

    private var frequencyBinding: Binding<WeighInReminder.Frequency> {
        Binding(
            get: { reminder.cadence.frequency },
            set: { applyFrequency($0) }
        )
    }

    private var weekdayBinding: Binding<Int> {
        Binding(
            get: { selectedWeekday },
            set: { applyWeekday($0) }
        )
    }

    private var unitBinding: Binding<WeighInReminder.CustomUnit> {
        Binding(
            get: { selectedUnit },
            set: { applyUnit($0) }
        )
    }

    private var timeBinding: Binding<Date> {
        Binding(
            get: { timeDate },
            set: { applyTime($0) }
        )
    }

    private var timeDate: Date {
        let calendar = AppCalendar.shared
        var components = calendar.dateComponents([.year, .month, .day], from: Date())
        components.hour = reminder.hour
        components.minute = reminder.minute
        return calendar.date(from: components) ?? Date()
    }

    private var countFieldWidth: CGFloat {
        let measured = (Self.countFieldTemplate as NSString)
            .size(withAttributes: [.font: AppUIFont.gramsChip])
            .width
        return ceil(measured) + 18
    }

    private func rowLabel(_ text: String) -> some View {
        Text(text)
            .font(AppFont.rowTitle)
            .kerning(-0.24)
            .foregroundStyle(AppColor.textPrimary)
    }

    private func menuLabel(_ text: String) -> some View {
        HStack(spacing: 4) {
            Text(text)
                .font(AppFont.subhead)
                .foregroundStyle(AppColor.textSecondary)
            Image(systemName: "chevron.up.chevron.down")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(AppColor.textTertiary)
        }
        .frame(minHeight: Self.controlHitSide)
        .contentShape(Rectangle())
    }

    private func handleToggle(_ enabled: Bool) {
        dismissKeyboard()
        var committed = reminder
        committed.enabled = enabled
        committed.anchorDay = .today()
        withAnimation(AppMotion.ease(duration: AppMotion.Duration.disclosureGrid)) {
            reminder = committed
        }
        Task { await commitToggle(committed) }
    }

    private func applyFrequency(_ frequency: WeighInReminder.Frequency) {
        dismissKeyboard()
        let cadence = WeighInReminder.Cadence.make(
            frequency: frequency,
            weekday: selectedWeekday,
            customCount: clampedCount,
            customUnit: selectedUnit
        )
        withAnimation(AppMotion.ease(duration: AppMotion.Duration.disclosureGrid)) {
            reminder.cadence = cadence
            reminder.anchorDay = .today()
        }
    }

    private func applyWeekday(_ weekday: Int) {
        reminder.cadence = .weekly(weekday: weekday)
        reminder.anchorDay = .today()
    }

    private func applyUnit(_ unit: WeighInReminder.CustomUnit) {
        dismissKeyboard()
        reminder.cadence = WeighInReminder.Cadence.make(
            frequency: .custom,
            weekday: selectedWeekday,
            customCount: clampedCount,
            customUnit: unit
        )
        reminder.anchorDay = .today()
    }

    private func applyCount() {
        let clamped = clampedCount
        let normalized = String(clamped)
        if countText != normalized {
            countText = normalized
        }
        reminder.cadence = WeighInReminder.Cadence.make(
            frequency: .custom,
            weekday: selectedWeekday,
            customCount: clamped,
            customUnit: selectedUnit
        )
        reminder.anchorDay = .today()
    }

    private func applyTime(_ date: Date) {
        let components = AppCalendar.shared.dateComponents([.hour, .minute], from: date)
        reminder.hour = components.hour ?? reminder.hour
        reminder.minute = components.minute ?? reminder.minute
        reminder.anchorDay = .today()
    }

    private var clampedCount: Int {
        let parsed = Int(countText) ?? WeighInReminder.customCountRange.lowerBound
        return min(
            max(parsed, WeighInReminder.customCountRange.lowerBound),
            WeighInReminder.customCountRange.upperBound
        )
    }

    private func handleScenePhase(_ phase: ScenePhase) {
        guard phase == .active else { return }
        Task { await refreshStatus() }
    }

    private func handleDone() {
        dismissKeyboard()
        dismiss()
    }

    private func handleOpenSettings() {
        guard let url = URL(string: UIApplication.openNotificationSettingsURLString) else { return }
        UIApplication.shared.open(url)
    }

    private func commitToggle(_ committed: WeighInReminder) async {
        if committed.enabled, await scheduler.authorizationStatus() == .notDetermined {
            _ = await scheduler.requestAuthorization()
        }
        await refreshStatus()
        await scheduler.sync(committed)
    }

    private func refreshStatus() async {
        status = await scheduler.authorizationStatus()
    }

    private func dismissKeyboard() {
        UIApplication.shared.sendAction(
            #selector(UIResponder.resignFirstResponder),
            to: nil,
            from: nil,
            for: nil
        )
    }

    private static func timeLabel(_ date: Date) -> String {
        let cycle = Locale.current.hourCycle
        guard cycle == .zeroToTwentyThree || cycle == .oneToTwentyFour else {
            return date.formatted(date: .omitted, time: .shortened)
        }
        return date.formatted(.dateTime.hour(.twoDigits(amPM: .omitted)).minute(.twoDigits))
    }

    private static func weekdayName(_ weekday: Int) -> String {
        let index = weekday - 1
        guard weekdaySymbols.indices.contains(index) else { return "" }
        return weekdaySymbols[index]
    }
}
