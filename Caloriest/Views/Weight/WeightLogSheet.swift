import SwiftUI
import UIKit

struct WeightLogSheet: View {

    private static let fieldTemplate = "888.8"

    let uid: String

    @Environment(\.dismiss) private var dismiss

    @State private var vm: WeightLogViewModel
    @State private var focused: Bool = true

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
                if vm.saveFailed {
                    errorText
                        .padding(.top, 10)
                }
                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity)
            .background(tapDismissLayer)
            .navigationTitle("Log weight")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { toolbarContent }
        }
        .sensoryFeedback(.warning, trigger: vm.clampCount)
    }

    @ToolbarContentBuilder
    private var toolbarContent: some ToolbarContent {
        ToolbarItem(placement: .cancellationAction) {
            Button("Cancel") { handleCancel() }
        }
        ToolbarItem(placement: .confirmationAction) {
            Button("Save") { handleSave() }
                .fontWeight(.semibold)
                .disabled(!vm.canSave)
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
            maxIntDigits: WeightLimits.maxIntDigits,
            precision: WeightLimits.precision,
            font: AppUIFont.numericInput,
            textColor: UIColor(AppColor.textPrimary),
            tintColor: UIColor(AppColor.accentSystem),
            width: fieldWidth,
            alignment: .center,
            placeholder: "0",
            onChange: { vm.setText($0) },
            onCommit: { vm.commitClamp() }
        )
        .frame(width: fieldWidth)
    }

    private var dayText: some View {
        Text(dayCaption)
            .font(AppFont.footnote)
            .foregroundStyle(AppColor.textSecondary)
    }

    private var hintText: some View {
        Text(WeightLimits.rangeHint)
            .font(AppFont.caption1)
            .foregroundStyle(AppColor.textTertiary)
    }

    private var errorText: some View {
        Text("Couldn't save. Check your connection and try again.")
            .font(AppFont.footnote)
            .foregroundStyle(AppColor.destructive)
            .multilineTextAlignment(.center)
            .padding(.horizontal, 32)
    }

    private var tapDismissLayer: some View {
        SheetBackground()
            .ignoresSafeArea()
            .contentShape(Rectangle())
            .gesture(TapGesture().onEnded { dismissKeyboard() }, including: focused ? .all : .none)
    }

    private var dayCaption: String {
        let absolute = AppCalendar.formatted(vm.day, format: "d MMM")
        guard RelativeDayLabel.of(vm.day, relativeTo: .today()) == .today else { return absolute }
        return "Today · \(absolute)"
    }

    private var kgBinding: Binding<String> {
        Binding(
            get: { vm.text },
            set: { vm.setText($0) }
        )
    }

    private var fieldWidth: CGFloat {
        let measured = (Self.fieldTemplate as NSString)
            .size(withAttributes: [.font: AppUIFont.numericInput])
            .width
        return ceil(measured) + 8
    }

    private func handleCancel() {
        dismissKeyboard()
        dismiss()
    }

    private func handleSave() {
        guard vm.canSave else { return }
        dismissKeyboard()
        Task {
            let saved = await vm.save(uid: uid)
            if saved {
                dismiss()
            }
        }
    }

    private func dismissKeyboard() {
        UIApplication.shared.sendAction(
            #selector(UIResponder.resignFirstResponder),
            to: nil,
            from: nil,
            for: nil
        )
    }
}
