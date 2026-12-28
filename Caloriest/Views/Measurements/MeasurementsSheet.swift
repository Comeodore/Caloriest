import SwiftUI

struct MeasurementsSheet: View {

    let uid: String
    let onSave: (BodyMeasurements) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var vm: MeasurementsViewModel
    @State private var focusedField: MeasurementKind?
    @State private var hint: FormHint?
    @State private var choosesDay: Bool = false
    @State private var dayToShow: CalendarDay?
    @State private var asksBeforeDiscard: Bool = false

    init(uid: String, viewModel: MeasurementsViewModel, onSave: @escaping (BodyMeasurements) -> Void = { _ in }) {
        self.uid = uid
        self.onSave = onSave
        self._vm = State(initialValue: viewModel)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    dayCard
                    ForEach(MeasurementKind.Region.allCases, id: \.self) { region in
                        SectionHeading(title: region.title)
                        card(region)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 24)
            }
            .scrollDismissesKeyboard(.interactively)
            .scrollIndicators(.hidden)
            .floatingBar(isShown: focusedField != nil) { keyboardBar }
            .background(KeyboardDismissLayer(backdrop: SheetBackground(), onTap: dismissKeyboard))
            .navigationTitle("Measurements")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { toolbarContent }
        }
        .hintToast($hint, over: .navigationBar)
        .hintOnProblem(vm.saveFailed ? String(localized: "Couldn't save. Try again.") : nil, in: $hint)
        .asksBeforeClosing(vm.hasChanges) { askBeforeClosing() }
        .discardAlert(
            message: "What you entered will be lost.",
            isPresented: $asksBeforeDiscard,
            onDiscard: handleDiscard
        )
        .sheet(isPresented: $choosesDay, onDismiss: askAboutChosenDay) {
            DayPickerSheet(selected: vm.day, lastDay: vm.today, markedDays: vm.recordedDays, onSelect: choose)
        }
    }

    @ToolbarContentBuilder
    private var toolbarContent: some ToolbarContent {
        ToolbarItem(placement: .cancellationAction) {
            Button("Cancel", action: handleCancel)
        }
        ToolbarItem(placement: .confirmationAction) {
            SaveToolbarButton(
                problem: vm.problem,
                isBusy: vm.saving,
                onProblem: { focusedField = vm.fieldToFix },
                onSave: save
            )
        }
    }

    private var keyboardBar: some View {
        let next = focusedField.flatMap(vm.next)
        return FieldsKeyboardBar(
            onNext: next.map { field in { focusedField = field } },
            onHideKeyboard: dismissKeyboard
        )
    }

    private var dayCard: some View {
        GlassSurface {
            Button(action: handleDayTap) {
                HStack(spacing: 8) {
                    Text("Date")
                        .foregroundStyle(AppColor.textPrimary)
                    Spacer(minLength: 8)
                    Text(vm.day.titleWithDate(relativeTo: vm.today))
                        .foregroundStyle(AppColor.textSecondary)
                    RowChevron()
                }
                .font(AppFont.subhead)
                .padding(.horizontal, 16)
                .frame(minHeight: 52)
                .contentShape(Rectangle())
            }
            .buttonStyle(.rowHighlight)
        }
    }

    private func card(_ region: MeasurementKind.Region) -> some View {
        GlassSurface {
            ForEach(region.parts, id: \.self) { part in
                row(part)
                    .hairlineBelow(part != region.parts.last)
            }
        }
    }

    private func row(_ part: MeasurementKind.Part) -> some View {
        NumberRow(
            label: LocalizedStringKey(part.title),
            unit: "cm",
            onLabelTap: { focusedField = part.kinds.first }
        ) {
            ForEach(part.kinds) { kind in
                HStack(spacing: 6) {
                    if let side = kind.side {
                        Text(side.letter)
                            .font(AppFont.footnote)
                            .foregroundStyle(AppColor.textSecondary)
                    }
                    NumberRowField(
                        text: Binding(get: { vm.text(of: kind) }, set: { vm.setText($0, of: kind) }),
                        isFocused: $focusedField.holds(kind),
                        limit: .girth,
                        widest: .girth,
                        placeholder: vm.placeholder(of: kind),
                        isInvalid: focusedField != kind && vm.isOutOfRange(kind),
                        onCommit: { vm.leave(kind) }
                    )
                }
            }
        }
    }

    private func dismissKeyboard() {
        focusedField = nil
        Keyboard.dismiss()
    }

    private func handleDayTap() {
        dismissKeyboard()
        dayToShow = nil
        choosesDay = true
    }

    private func choose(_ day: CalendarDay) {
        guard day != vm.day else { return }
        if vm.hasChanges {
            dayToShow = day
        } else {
            show(day)
        }
    }

    private func askAboutChosenDay() {
        if dayToShow != nil { asksBeforeDiscard = true }
    }

    private func show(_ day: CalendarDay) {
        withAnimation(AppMotion.ease) { vm.show(day) }
    }

    private func handleCancel() {
        if vm.hasChanges {
            askBeforeClosing()
        } else {
            dismissKeyboard()
            dismiss()
        }
    }

    private func askBeforeClosing() {
        dismissKeyboard()
        dayToShow = nil
        asksBeforeDiscard = true
    }

    private func handleDiscard() {
        if let dayToShow {
            show(dayToShow)
        } else {
            dismiss()
        }
    }

    private func save() {
        dismissKeyboard()
        Task {
            guard await vm.save(uid: uid) else { return }
            onSave(vm.measured)
            dismiss()
        }
    }
}
