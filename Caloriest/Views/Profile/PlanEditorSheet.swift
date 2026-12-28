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
    @Bindable var vm: PlanEditorViewModel

    @State private var confirmsLowTarget: Bool = false
    @State private var asksBeforeDiscard: Bool = false
    @State private var hint: FormHint?
    @Environment(\.dismiss) private var dismiss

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
                .animation(AppMotion.ease, value: vm.calculatedKcal)
                .animation(AppMotion.ease, value: vm.usesCalculatedTarget)
            }
            .scrollIndicators(.hidden)
            .scrollDismissesKeyboard(.interactively)
            .background(SheetBackground().ignoresSafeArea())
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { toolbarContent }
        }
        .onAppear {
            if section == .goal { vm.acceptShownTarget() }
        }
        .hintToast($hint, over: .navigationBar)
        .animation(AppMotion.ease, value: vm.draft.goal)
        .asksBeforeClosing(vm.hasChanges) { asksBeforeDiscard = true }
        .discardAlert(message: "Your plan will stay as it was.", isPresented: $asksBeforeDiscard) { dismiss() }
        .modifier(
            LowTargetWeightAlert(draft: vm.draft, isPresented: $confirmsLowTarget, onKeep: save)
        )
    }

    private func handleCancel() {
        Wheels.settle()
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
            SaveToolbarButton(problem: missing, onProblem: {}, onSave: handleSave)
        }
    }

    @ViewBuilder private var fields: some View {
        @Bindable var draft = vm.draft
        switch section {
        case .goal:
            ChoiceList(options: ChoiceOption<Goal>.all, selection: $draft.goal)
            if draft.goal != .maintain {
                OnbTargetWeightCard(draft: draft)
                if !draft.paceStops.isEmpty {
                    OnbPaceCard(draft: draft)
                }
            }
        case .activity:
            ChoiceList(options: ChoiceOption<ActivityLevel>.all, selection: $draft.activity)
        case .aboutYou:
            aboutYou(draft)
        }
    }

    private func aboutYou(_ draft: OnboardingDraftViewModel) -> some View {
        @Bindable var draft = draft
        return VStack(spacing: 16) {
            ChoiceList(options: ChoiceOption<Sex>.all, selection: $draft.sex)
            OnbBento {
                DatePicker("Birth date", selection: birthDate, in: birthDates, displayedComponents: .date)
                    .font(AppFont.subhead)
                    .padding(.horizontal, 18)
                    .padding(.vertical, 12)
            }
            OnbBento {
                MeasureColumn(title: "Height, cm") {
                    HeightWheel(cm: Binding(
                        get: { draft.heightCm ?? WheelStart.heightCm },
                        set: { draft.heightCm = $0 }
                    ))
                }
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

    private var missing: String? {
        if section == .goal, vm.draft.goal != .maintain {
            if let noTargetText = vm.draft.noTargetText { return noTargetText }
            guard vm.draft.targetKg != nil else { return String(localized: "Enter your target weight") }
        }
        return vm.draft.heightCm == nil ? String(localized: "Enter your height") : nil
    }

    private var newKcal: String {
        vm.calculatedKcal.map { Quantity.kcal($0) } ?? "— kcal"
    }

    private var dailyTarget: some View {
        CaloriesCardSurface(padding: 16) {
            VStack(alignment: .leading, spacing: 8) {
                if let manualKcal = vm.manualKcal {
                    Toggle(isOn: $vm.usesCalculatedTarget) {
                        Text("Use the calculated daily target, \(newKcal)")
                            .font(AppFont.rowTitle)
                            .foregroundStyle(AppColor.textPrimary)
                    }
                    .tint(AppColor.accentSystem)
                    if !vm.usesCalculatedTarget {
                        note("Your daily target stays at \(Quantity.kcal(manualKcal)), because you set it yourself.")
                    }
                } else {
                    HStack(spacing: 8) {
                        Text("Daily target")
                        Spacer(minLength: 0)
                        Text("\(newKcal)")
                            .contentTransition(.numericText(value: Double(vm.calculatedKcal ?? 0)))
                    }
                    .font(AppFont.rowTitle)
                    .monospacedDigit()
                    .foregroundStyle(AppColor.textPrimary)
                    if let (before, latestKg) = vm.recalculation {
                        weightCaption(before: before, latestKg: latestKg)
                    }
                }
                if vm.isRaisedToFloor {
                    note("Raised to the safe minimum for you.")
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func weightCaption(before: CalculatedTarget, latestKg: Double) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(vm.isRecalculated
                ? "Recalculated for your latest weight, \(Quantity.kilograms(latestKg))"
                : "Calculated for \(Quantity.kilograms(before.forKg))")
            Text(vm.isRecalculated
                ? "Was \(Quantity.kcal(before.kcal)) for \(Quantity.kilograms(before.forKg))"
                : whatRecalculates(forKg: latestKg))
        }
        .font(AppFont.footnote)
        .foregroundStyle(AppColor.textSecondary)
        .lineLimit(1)
        .contentTransition(.opacity)
    }

    private func whatRecalculates(forKg kg: Double) -> LocalizedStringKey {
        let weight = Quantity.kilograms(kg)
        return switch section {
        case .goal: "A new goal or pace recalculates it for \(weight)"
        case .activity: "A new activity recalculates it for \(weight)"
        case .aboutYou: "A change here recalculates it for \(weight)"
        }
    }

    private func note(_ text: LocalizedStringKey) -> some View {
        Text(text)
            .font(AppFont.footnote)
            .foregroundStyle(AppColor.textSecondary)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func handleSave() {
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
