import SwiftUI
import UIKit

struct WeightLogSheet: View {

    let uid: String

    @Environment(\.dismiss) private var dismiss
    @Environment(DayClock.self) private var dayClock

    @State private var vm: WeightLogViewModel
    @State private var focused: Bool = true
    @State private var hint: FormHint?

    init(uid: String, viewModel: WeightLogViewModel) {
        self.uid = uid
        self._vm = State(initialValue: viewModel)
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                Spacer(minLength: 0)
                valueRow
                dayText
                    .padding(.top, 14)
                hintText
                    .padding(.top, 4)
                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity)
            .background(tapDismissLayer)
            .navigationTitle("Weight")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { toolbarContent }
        }
        .hintToast($hint, over: .navigationBar)
        .hintOnProblem(problem, in: $hint)
        .onChange(of: vm.rangeErrorCount) { _, _ in hint = .problem(NumericLimit.weight.message) }
        .sensoryFeedback(.warning, trigger: vm.rangeErrorCount)
        .alert(confirmTitle, isPresented: $vm.kgToConfirm.isPresent()) {
            Button("Save") { handleConfirm() }
            Button("Change", role: .cancel) { focused = true }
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
                onProblem: { focused = true },
                onSave: handleSave
            )
        }
    }

    private var valueRow: some View {
        HStack(alignment: .lastTextBaseline, spacing: 8) {
            field
            Text("kg")
                .font(AppFont.unitLabel)
                .foregroundStyle(AppColor.textSecondary)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(
            RoundedRectangle(cornerRadius: Radius.input, style: .continuous)
                .fill(AppColor.bgTint)
        )
    }

    private var field: some View {
        NumericTextField(
            text: kgBinding,
            isFocused: $focused,
            limit: .weight,
            font: AppUIFont.numericInput,
            textColor: UIColor(vm.showsRangeError ? AppColor.destructive : AppColor.textPrimary),
            tintColor: UIColor(AppColor.accentSystem),
            width: fieldWidth,
            alignment: .center,
            placeholder: "0",
            onChange: { vm.setText($0) },
            onCommit: { vm.finishTyping() }
        )
        .frame(width: fieldWidth)
    }

    private var dayText: some View {
        Text(dayCaption)
            .font(AppFont.footnote)
            .foregroundStyle(AppColor.textSecondary)
    }

    private var hintText: some View {
        Text(NumericLimit.weight.message)
            .font(AppFont.caption1)
            .foregroundStyle(AppColor.textTertiary)
    }

    private var problem: String? {
        if vm.saveFailed { return String(localized: "Couldn't save. Try again.") }
        return vm.showsRangeError ? NumericLimit.weight.message : nil
    }

    private var tapDismissLayer: some View {
        SheetBackground()
            .ignoresSafeArea()
            .contentShape(Rectangle())
            .gesture(TapGesture().onEnded { Keyboard.dismiss() }, including: focused ? .all : .none)
    }

    private var dayCaption: String {
        let absolute = AppCalendar.formatted(vm.day, format: "d MMM")
        guard let relative = RelativeDayLabel.of(vm.day, relativeTo: dayClock.today) else { return absolute }
        return "\(relative.title) · \(absolute)"
    }

    private var confirmTitle: LocalizedStringKey {
        "Is \((vm.parsedKg ?? 0).formatted()) kg right?"
    }

    private var kgBinding: Binding<String> {
        Binding(
            get: { vm.text },
            set: { vm.setText($0) }
        )
    }

    private var fieldWidth: CGFloat {
        AppUIFont.numericInput.width(of: .weight)
    }

    private func handleCancel() {
        Keyboard.dismiss()
        dismiss()
    }

    private func handleSave() {
        guard vm.canSave else { return }
        Keyboard.dismiss()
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
