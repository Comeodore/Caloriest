import SwiftUI

struct PlanEditorSheet: View {

    enum Section: String, Identifiable {
        case goal
        case activity
        case aboutYou

        var id: String {
            rawValue
        }
    }

    private static let youngestAge: Int = 13
    private static let earliestBirthYear: Int = 1920

    let uid: String
    let section: Section

    @State private var vm: PlanEditorViewModel
    @State private var targetFocused: Bool = false
    @State private var heightFocused: Bool = false
    @State private var confirmsLowTarget: Bool = false
    @State private var asksBeforeDiscard: Bool = false
    @Environment(\.dismiss) private var dismiss

    init(uid: String, section: Section, viewModel: PlanEditorViewModel) {
        self.uid = uid
        self.section = section
        self._vm = State(initialValue: viewModel)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    fields
                    dailyTarget
                }
                .padding(.horizontal, 16)
                .padding(.top, 12)
                .padding(.bottom, 48)
                .animation(AppMotion.ease, value: vm.draft.dailyKcal)
                .animation(AppMotion.ease, value: [vm.usesCalculatedTarget, missing != nil])
            }
            .scrollIndicators(.hidden)
            .scrollDismissesKeyboard(.interactively)
            .background(SheetBackground().ignoresSafeArea())
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { toolbarContent }
        }
        .animation(AppMotion.ease, value: vm.draft.goal)
        .asksBeforeClosing(vm.hasChanges) { asksBeforeDiscard = true }
        .alert("Discard your changes?", isPresented: $asksBeforeDiscard) {
            Button("Keep editing", role: .cancel) {}
            Button("Discard", role: .destructive) { dismiss() }
        } message: {
            Text("Your plan will stay as it was.")
        }
        .modifier(
            LowTargetWeightAlert(draft: vm.draft, isPresented: $confirmsLowTarget, onKeep: save) {
                targetFocused = true
            }
        )
    }

    private func handleCancel() {
        if vm.hasChanges {
            asksBeforeDiscard = true
        } else {
            dismiss()
        }
    }

    private var title: LocalizedStringKey {
        switch section {
        case .goal: "Goal"
        case .activity: "Activity"
        case .aboutYou: "About you"
        }
    }

    @ToolbarContentBuilder
    private var toolbarContent: some ToolbarContent {
        ToolbarItem(placement: .cancellationAction) {
            Button("Cancel", action: handleCancel)
        }
        ToolbarItem(placement: .confirmationAction) {
            Button("Save", action: handleSave)
                .fontWeight(.semibold)
                .disabled(missing != nil)
        }
    }

    @ViewBuilder private var fields: some View {
        @Bindable var draft = vm.draft
        switch section {
        case .goal:
            OnbGoalList(selection: $draft.goal)
            if draft.goal != .maintain {
                OnbTargetWeightCard(draft: draft, focused: $targetFocused)
                if !draft.paceStops.isEmpty {
                    OnbPaceCard(draft: draft)
                }
            }
        case .activity:
            OnbActivityList(selection: $draft.activity)
        case .aboutYou:
            aboutYou(draft)
        }
    }

    private func aboutYou(_ draft: OnboardingDraftViewModel) -> some View {
        @Bindable var draft = draft
        return VStack(spacing: 16) {
            OnbBento {
                OnbSexSeg(value: $draft.sex)
                    .padding(.top, 12)
                    .padding(.bottom, 4)
            }
            OnbBento {
                DatePicker("Birth date", selection: birthDate, in: birthDates, displayedComponents: .date)
                    .font(AppFont.subhead)
                    .padding(.horizontal, 18)
                    .padding(.vertical, 12)
            }
            OnbBento {
                OnbNumericRow(
                    label: String(localized: "Height"),
                    value: $draft.heightCm,
                    focused: $heightFocused,
                    unit: String(localized: "cm"),
                    minimum: HeightLimits.minCm,
                    maximum: HeightLimits.maxCm,
                    step: 0.1,
                    precision: 1,
                    hintAsSubtitle: true
                )
            }
        }
    }

    private var birthDate: Binding<Date> {
        Binding(
            get: { vm.draft.dateOfBirth ?? birthDates.upperBound },
            set: { vm.draft.dateOfBirth = $0 }
        )
    }

    private var birthDates: ClosedRange<Date> {
        let calendar = AppCalendar.shared
        let today = calendar.startOfDay(for: AppClock.now())
        let latest = calendar.date(byAdding: .year, value: -Self.youngestAge, to: today) ?? today
        let earliest = calendar.date(from: DateComponents(year: Self.earliestBirthYear, month: 1, day: 1)) ?? latest
        return min(earliest, latest)...latest
    }

    private var missing: LocalizedStringKey? {
        if section == .goal, vm.draft.goal != .maintain {
            if vm.draft.targetKg == nil { return "Enter your target weight" }
            if vm.draft.targetProblem != nil { return "Choose another target weight" }
        }
        return vm.draft.heightCm == nil ? "Enter your height" : nil
    }

    @ViewBuilder private var dailyTarget: some View {
        if let missing {
            Text(missing)
                .font(AppFont.footnote)
                .foregroundStyle(AppColor.textSecondary)
                .padding(.horizontal, 4)
        } else if let newKcal = vm.draft.dailyKcal {
            CaloriesCardSurface(padding: 16) {
                VStack(alignment: .leading, spacing: 8) {
                    if let manualKcal = vm.manualKcal {
                        Toggle(isOn: $vm.usesCalculatedTarget) {
                            Text("Use the calculated daily target, \(KcalFormat.plain(newKcal)) kcal")
                                .font(AppFont.rowTitle)
                                .foregroundStyle(AppColor.textPrimary)
                        }
                        .tint(AppColor.accentSystem)
                        if !vm.usesCalculatedTarget {
                            note("Your daily target stays at \(KcalFormat.plain(manualKcal)) kcal, because you set it yourself.")
                        }
                    } else {
                        HStack(spacing: 8) {
                            Text("Daily target")
                            Spacer(minLength: 0)
                            Text("\(KcalFormat.plain(newKcal)) kcal")
                                .contentTransition(.numericText(value: Double(newKcal)))
                        }
                        .font(AppFont.rowTitle)
                        .monospacedDigit()
                        .foregroundStyle(AppColor.textPrimary)
                    }
                    if vm.draft.floorEngaged {
                        note("Raised to the safe minimum for you.")
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    private func note(_ text: LocalizedStringKey) -> some View {
        Text(text)
            .font(AppFont.footnote)
            .foregroundStyle(AppColor.textSecondary)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func handleSave() {
        targetFocused = false
        heightFocused = false
        if vm.targetNeedsConfirmation {
            confirmsLowTarget = true
        } else {
            save()
        }
    }

    private func save() {
        if vm.save(uid: uid) {
            dismiss()
        }
    }
}
