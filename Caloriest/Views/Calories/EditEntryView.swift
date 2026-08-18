import SwiftUI

struct EditEntryView: View {

    let entry: DiaryEntry
    let uid: String

    @State private var vm: EditEntryViewModel
    @State private var gramsText: String = ""
    @State private var invalidPulseCount: Int = 0
    @State private var nameFocused = false
    @State private var brandFocused = false
    @State private var gramsFocused = false
    @State private var portionFocused = false
    @Environment(\.dismiss) private var dismiss

    init(entry: DiaryEntry, uid: String) {
        self.entry = entry
        self.uid = uid
        let model = EditEntryViewModel(entry: entry)
        _vm = State(initialValue: model)
        _gramsText = State(initialValue: MacroFormat.oneDecimal(model.grams))
    }

    var body: some View {
        VStack(spacing: 0) {
            SheetHeader(
                title: "Edit",
                leading: .cancel(onTap: handleCancel),
                ctaTitle: "Save",
                ctaEnabled: vm.canSave && !vm.saving,
                onCta: handleCommit
            )
            ScrollView {
                VStack(spacing: 0) {
                    sectionEyebrow("Name")
                    nameCard
                    sectionEyebrow("Brand")
                    brandCard
                    sectionEyebrow("Amount")
                    gramsCard
                    servingChipsRow
                    sectionEyebrow("This serving")
                    nutritionCard
                    if vm.showsPortionControls {
                        sectionEyebrow("Portion size")
                        portionRow
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 24)
                .padding(.top, 8)
                .animation(AppMotion.ease(duration: AppMotion.Duration.segmentedThumb), value: vm.showsPortionControls)
            }
            .scrollDismissesKeyboard(.interactively)
            .scrollIndicators(.hidden)
            .safeAreaInset(edge: .bottom) {
                KeyboardDismissButton(visible: anyFieldFocused, onTap: dismissKeyboard)
            }
        }
        .background(tapOutsideDismissLayer)
        .task { await vm.loadPortion(uid: uid) }
        .sensoryFeedback(.warning, trigger: invalidPulseCount)
        .onChange(of: vm.grams) { _, newValue in
            if (Double(gramsText) ?? -1) != newValue {
                gramsText = newValue == 0 ? "" : MacroFormat.oneDecimal(newValue)
            }
        }
        .alert("That's a large portion", isPresented: softCapBinding) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Capped at \(MacroFormat.oneDecimal(EditEntryViewModel.maxGrams)) g.")
        }
    }

    private var nameCard: some View {
        CaloriesCardSurface(padding: 16) {
            QuickAddNameField(text: $vm.name, placeholder: "Food name", isFocused: $nameFocused)
                .frame(maxWidth: .infinity, alignment: .leading)
                .frame(height: 24)
        }
    }

    private var brandCard: some View {
        CaloriesCardSurface(padding: 16) {
            QuickAddNameField(text: $vm.brand, placeholder: "Brand (optional)", isFocused: $brandFocused)
                .frame(maxWidth: .infinity, alignment: .leading)
                .frame(height: 24)
        }
    }

    private var gramsCard: some View {
        CaloriesCardSurface(padding: 20) {
            VStack(spacing: 0) {
                HStack(spacing: 10) {
                    stepperButton(decrement: true) {
                        vm.adjustGrams(by: -10)
                    }
                    NumericTextField(
                        text: $gramsText,
                        isFocused: $gramsFocused,
                        maxIntDigits: 3,
                        precision: 1,
                        font: AppUIFont.numericInput,
                        textColor: UIColor(AppColor.textPrimary),
                        tintColor: UIColor(AppColor.accentSystem),
                        alignment: .center,
                        placeholder: "100",
                        kerning: -1.2
                    ) { vm.setGramsFromText(Double($0) ?? 0) }
                        .frame(maxWidth: .infinity)
                    stepperButton(decrement: false) {
                        vm.adjustGrams(by: 10)
                    }
                }
                Text(MacroFormat.unitLong(isLiquid: vm.isLiquid))
                    .font(AppFont.caption1)
                    .kerning(0.4)
                    .foregroundStyle(AppColor.textTertiary)
                    .frame(maxWidth: .infinity)
                    .padding(.top, 4)
            }
        }
    }

    @ViewBuilder
    private var servingChipsRow: some View {
        if let portion = vm.committedPortion {
            PortionChipsRow(portion: portion, isLiquid: vm.isLiquid, onSelect: vm.setGrams)
                .padding(.top, 12)
        }
    }

    private var portionRow: some View {
        PortionEditRow(
            text: portionTextBinding,
            isFocused: $portionFocused,
            isLiquid: vm.isLiquid,
            onCommit: handlePortionCommit
        )
    }

    private var nutritionCard: some View {
        CaloriesCardSurface(padding: 16) {
            VStack(spacing: 12) {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text("Calories")
                        .font(AppFont.subhead)
                        .foregroundStyle(AppColor.textSecondary)
                    Spacer(minLength: 0)
                    Text(KcalFormat.plain(vm.computedMacros.kcal))
                        .font(AppFont.mealKcal)
                        .foregroundStyle(AppColor.textPrimary)
                        .contentTransition(.numericText(value: Double(KcalFormat.rounded(vm.computedMacros.kcal))))
                        .animation(
                            AppMotion.ease(duration: AppMotion.Duration.segmentedThumb),
                            value: KcalFormat.rounded(vm.computedMacros.kcal)
                        )
                    Text("kcal")
                        .font(AppFont.kcalUnitSmall)
                        .foregroundStyle(AppColor.textTertiary)
                }
                HairlineSeparator()
                HStack(spacing: 0) {
                    macroColumn(tint: AppColor.accentProtein, label: "Protein", value: vm.computedMacros.p)
                    macroColumn(tint: AppColor.accentFat, label: "Fat", value: vm.computedMacros.f)
                    macroColumn(tint: AppColor.accentCarbs, label: "Carbs", value: vm.computedMacros.c)
                }
            }
        }
    }

    private func macroColumn(tint: Color, label: String, value: Double) -> some View {
        VStack(spacing: 4) {
            HStack(spacing: 6) {
                Circle()
                    .fill(tint)
                    .frame(width: 8, height: 8)
                Text(label)
                    .font(AppFont.footnote)
                    .foregroundStyle(AppColor.textSecondary)
            }
            Text("\(MacroFormat.grams(value)) g")
                .font(.system(size: 15, weight: .semibold, design: .rounded).monospacedDigit())
                .foregroundStyle(AppColor.textPrimary)
                .contentTransition(.numericText(value: Double(MacroFormat.grams(value))))
                .animation(AppMotion.ease(duration: AppMotion.Duration.segmentedThumb), value: MacroFormat.grams(value))
        }
        .frame(maxWidth: .infinity)
    }

    private var anyFieldFocused: Bool {
        nameFocused || brandFocused || gramsFocused || portionFocused
    }

    private var portionTextBinding: Binding<String> {
        Binding(
            get: { vm.portionText },
            set: { vm.setPortionText($0) }
        )
    }

    private var tapOutsideDismissLayer: some View {
        SheetBackground()
            .ignoresSafeArea()
            .contentShape(Rectangle())
            .onTapGesture {
                dismissKeyboard()
            }
    }

    private var softCapBinding: Binding<Bool> {
        Binding(
            get: { vm.showsSoftCapToast },
            set: { vm.showsSoftCapToast = $0 }
        )
    }

    private func sectionEyebrow(_ text: String) -> some View {
        Text(text)
            .font(AppFont.eyebrow)
            .kerning(0.6)
            .foregroundStyle(AppColor.textSecondary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 4)
            .padding(.top, 16)
            .padding(.bottom, 8)
    }

    private func stepperButton(
        decrement: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            ZStack {
                Circle().fill(AppColor.bgTint)
                Image(systemName: decrement ? "minus" : "plus")
                    .font(.system(size: 18, weight: .medium))
                    .foregroundStyle(AppColor.textPrimary)
            }
            .frame(width: 44, height: 44)
        }
        .buttonStyle(.plain)
    }

    private func handlePortionCommit() {
        let clamped = withAnimation(AppMotion.ease(duration: AppMotion.Duration.segmentedThumb)) {
            vm.commitPortionText()
        }
        if clamped {
            invalidPulseCount += 1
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

    private func handleCancel() {
        dismissKeyboard()
        dismiss()
    }

    private func handleCommit() {
        guard !vm.saving else { return }
        dismissKeyboard()
        Task {
            let didCommit = await vm.commit(uid: uid)
            if didCommit {
                dismiss()
            }
        }
    }
}
