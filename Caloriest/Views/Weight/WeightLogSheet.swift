import SwiftUI

struct WeightLogSheet: View {

    let uid: String

    @Environment(\.dismiss) private var dismiss
    @Environment(DayClock.self) private var dayClock

    @State private var vm: WeightLogViewModel
    @State private var hint: FormHint?

    init(uid: String, viewModel: WeightLogViewModel) {
        self.uid = uid
        self._vm = State(initialValue: viewModel)
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                Spacer(minLength: 0)
                WeightWheel(kg: kgBinding)
                    .frame(height: WheelPicker.height)
                dayText
                    .padding(.top, 8)
                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity)
            .background(SheetBackground().ignoresSafeArea())
            .navigationTitle("Weight, kg")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { toolbarContent }
        }
        .hintToast($hint, over: .navigationBar)
        .hintOnProblem(problem, in: $hint)
        .onAppear {
            if vm.parsedKg == nil { vm.setText(MacroFormat.oneDecimal(WheelStart.weightKg)) }
        }
        .alert(confirmTitle, isPresented: $vm.kgToConfirm.isPresent()) {
            Button("Save") { handleConfirm() }
            Button("Change", role: .cancel) {}
        } message: {
            Text("That is far from your last weight.")
        }
    }

    @ToolbarContentBuilder
    private var toolbarContent: some ToolbarContent {
        ToolbarItem(placement: .cancellationAction) {
            Button("Cancel") { handleCancel() }
        }
        ToolbarItem(placement: .confirmationAction) {
            SaveToolbarButton(
                problem: vm.parsedKg == nil ? String(localized: "Enter your weight") : nil,
                isBusy: vm.saving,
                onProblem: {},
                onSave: handleSave
            )
        }
    }

    private var dayText: some View {
        Text(dayCaption)
            .font(AppFont.footnote)
            .foregroundStyle(AppColor.textSecondary)
    }

    private var problem: String? {
        if vm.saveFailed { return String(localized: "Couldn't save. Try again.") }
        return nil
    }

    private var dayCaption: String {
        let absolute = AppCalendar.formatted(vm.day, format: "d MMM")
        guard let relative = RelativeDayLabel.of(vm.day, relativeTo: dayClock.today) else { return absolute }
        return "\(relative.title) · \(absolute)"
    }

    private var confirmTitle: LocalizedStringKey {
        "Is \(Quantity.kilograms(vm.parsedKg ?? 0)) right?"
    }

    private var kgBinding: Binding<Double> {
        Binding(
            get: { vm.parsedKg ?? WheelStart.weightKg },
            set: { vm.setText(MacroFormat.oneDecimal($0)) }
        )
    }

    private func handleCancel() {
        dismiss()
    }

    private func handleSave() {
        guard vm.canSave else { return }
        Task {
            let saved = await vm.save(uid: uid)
            if saved {
                dismiss()
            }
        }
    }

    private func handleConfirm() {
        Task {
            if await vm.saveConfirmed(uid: uid) {
                dismiss()
            }
        }
    }
}
