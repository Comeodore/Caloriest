import CaloriestShared
import OSLog
import SwiftUI

struct PortionPickerView: View {

    private static let logger: Logger = .caloriest(.addFood)

    let selected: SelectedFood
    let meal: Meal
    let uid: String
    let day: CalendarDay
    @Binding var route: [AddSheetRoute]
    let onCommitted: () -> Void

    @State private var vm: PortionViewModel
    @State private var gramsText: String = ""
    @Environment(\.dismiss) private var dismiss

    init(
        selected: SelectedFood,
        meal: Meal,
        uid: String,
        day: CalendarDay,
        route: Binding<[AddSheetRoute]>,
        onCommitted: @escaping () -> Void
    ) {
        self.selected = selected
        self.meal = meal
        self.uid = uid
        self.day = day
        self._route = route
        self.onCommitted = onCommitted
        self._vm = State(initialValue: PortionViewModel(selected: selected, meal: meal, day: day))
    }

    var body: some View {
        VStack(spacing: 0) {
            AddFoodSheetHeader(
                title: "Portion",
                leading: .back { handleBack() },
                doneEnabled: false,
                onDone: handleNoop
            )
            ScrollView {
                VStack(spacing: 0) {
                    foodHeader
                        .padding(.top, 8)
                    sectionEyebrow("Amount")
                    gramsCard
                    if vm.hasCommonServings {
                        commonServingsRow
                            .padding(.top, 12)
                    }
                    sectionEyebrow("This portion")
                    previewCard
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 24)
            }
            .scrollDismissesKeyboard(.interactively)
            .scrollIndicators(.hidden)
            ctaBar
        }
        .background(tapOutsideDismissLayer)
        .toolbar(.hidden, for: .navigationBar)
        .accessibilityElement(children: .contain)
        .onAppear {
            Self.logger.info("[AddFood] PortionPickerView.appear meal=\(meal.rawValue, privacy: .public)")
        }
        .onDisappear {
            Self.logger.info("[AddFood] PortionPickerView.disappear meal=\(meal.rawValue, privacy: .public)")
        }
        .onChange(of: vm.grams) { _, newValue in
            let text = String(newValue)
            if gramsText != text { gramsText = text }
        }
        .alert("That's a large portion", isPresented: softCapBinding) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Capped at \(PortionViewModel.maxGrams) g.")
        }
    }

    private var foodHeader: some View {
        CaloriesCardSurface(padding: 16) {
            HStack(spacing: 12) {
                FoodThumb(foodId: nil, name: selected.name, size: 48, radius: 12)
                VStack(alignment: .leading, spacing: 2) {
                    Text(selected.name)
                        .font(AppFont.rowTitle)
                        .kerning(-0.24)
                        .foregroundStyle(AppColor.textPrimary)
                        .lineLimit(2)
                    if let brand = selected.brand, !brand.isEmpty {
                        Text(brand)
                            .font(AppFont.footnote)
                            .foregroundStyle(AppColor.textSecondary)
                            .lineLimit(1)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    private var gramsCard: some View {
        CaloriesCardSurface(padding: 20) {
            VStack(spacing: 0) {
                HStack(spacing: 10) {
                    stepperButton(
                        decrement: true,
                        identifier: AccessibilityID.AddFoodSheet.Portion.stepperMinus
                    ) {
                        vm.adjustGrams(by: -10)
                    }
                    TextField("100", text: $gramsText)
                        .font(AppFont.numericInput)
                        .kerning(-1.2)
                        .foregroundStyle(AppColor.textPrimary)
                        .multilineTextAlignment(.center)
                        .keyboardType(.numberPad)
                        .frame(maxWidth: .infinity)
                        .accessibilityLabel("Grams")
                        .accessibilityIdentifier(AccessibilityID.AddFoodSheet.Portion.gramsField)
                        .onChange(of: gramsText) { _, newValue in
                            let sanitized = String(newValue.digitsOnly.prefix(4))
                            if sanitized != newValue { gramsText = sanitized }
                            vm.setGrams(Int(sanitized) ?? 0)
                        }
                    stepperButton(
                        decrement: false,
                        identifier: AccessibilityID.AddFoodSheet.Portion.stepperPlus
                    ) {
                        vm.adjustGrams(by: 10)
                    }
                }
                Text("grams")
                    .font(AppFont.caption1)
                    .kerning(0.4)
                    .foregroundStyle(AppColor.textTertiary)
                    .frame(maxWidth: .infinity)
                    .padding(.top, 4)
            }
        }
    }

    private var commonServingsRow: some View {
        HStack(spacing: 10) {
            ForEach(Array(servingChips.enumerated()), id: \.offset) { _, chip in
                Button {
                    handleServingTap(grams: chip.grams)
                } label: {
                    Text(chip.label)
                        .font(AppFont.chipLabel)
                        .foregroundStyle(AppColor.textPrimary)
                        .frame(maxWidth: .infinity, minHeight: 36)
                        .background(
                            Capsule(style: .continuous)
                                .fill(AppColor.bgTint)
                        )
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var previewCard: some View {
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
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(AccessibilityID.AddFoodSheet.Portion.livePreview)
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
        }
        .frame(maxWidth: .infinity)
    }

    private var ctaBar: some View {
        Button {
            handleCommit()
        } label: {
            Text("Add to \(meal.displayName)")
                .font(AppFont.headline)
                .foregroundStyle(AppColor.textOnAccent)
                .frame(maxWidth: .infinity, minHeight: 50)
                .background(
                    Capsule(style: .continuous)
                        .fill(AppColor.accentSystem)
                )
        }
        .buttonStyle(.plain)
        .disabled(vm.saving)
        .padding(.horizontal, 16)
        .padding(.top, 8)
        .padding(.bottom, 12)
        .accessibilityIdentifier(AccessibilityID.AddFoodSheet.Portion.addButton)
    }

    private var tapOutsideDismissLayer: some View {
        AppColor.bgBase
            .ignoresSafeArea()
            .contentShape(Rectangle())
            .onTapGesture {
                dismissKeyboard()
            }
    }

    private struct ServingChip {
        let label: String
        let grams: Int
    }

    private var servingChips: [ServingChip] {
        let labels = ["0.5×", "1×", "2×"]
        return zip(labels, vm.commonServingGrams).map { ServingChip(label: $0.0, grams: $0.1) }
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
        identifier: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            ZStack {
                Circle().fill(AppColor.bgTint)
                if decrement {
                    MinusIcon(size: 18, color: AppColor.textPrimary)
                } else {
                    PlusIcon(size: 18, color: AppColor.textPrimary)
                }
            }
            .frame(width: 44, height: 44)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(decrement ? "Decrease grams by 10" : "Increase grams by 10")
        .accessibilityIdentifier(identifier)
    }

    private func dismissKeyboard() {
        UIApplication.shared.sendAction(
            #selector(UIResponder.resignFirstResponder),
            to: nil,
            from: nil,
            for: nil
        )
    }

    private func handleServingTap(grams: Int) {
        Self.logger.info("[AddFood] PortionPickerView.serving tap grams=\(grams, privacy: .public)")
        vm.setGrams(grams)
    }

    private func handleBack() {
        Self.logger.info("[AddFood] PortionPickerView.back meal=\(meal.rawValue, privacy: .public)")
        dismissKeyboard()
        if route.isEmpty {
            dismiss()
        } else {
            route.removeLast()
        }
    }

    private func handleCommit() {
        guard !vm.saving else { return }
        dismissKeyboard()
        Self.logger.info("[AddFood] PortionPickerView.commit tap meal=\(meal.rawValue, privacy: .public)")
        Task {
            let didCommit = await vm.commit(uid: uid)
            if didCommit {
                onCommitted()
            }
        }
    }

    private func handleNoop() {}
}
