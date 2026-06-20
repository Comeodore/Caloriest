import CaloriestShared
import OSLog
import SwiftUI

struct AmountOneView: View {

    private static let logger: Logger = .caloriest(.addFood)

    let item: CartItem
    let meal: Meal
    let uid: String
    let day: CalendarDay
    @Binding var route: [AddSheetRoute]
    let onCommitted: () -> Void

    @State private var vm: CartCommitViewModel
    @State private var gramsText: String
    @State private var invalidPulseCount: Int = 0
    @State private var gramsFocused = false
    @Environment(\.dismiss) private var dismiss

    init(
        item: CartItem,
        meal: Meal,
        uid: String,
        day: CalendarDay,
        route: Binding<[AddSheetRoute]>,
        onCommitted: @escaping () -> Void
    ) {
        self.item = item
        self.meal = meal
        self.uid = uid
        self.day = day
        self._route = route
        self.onCommitted = onCommitted
        let model = CartCommitViewModel(items: [item], meal: meal, day: day)
        self._vm = State(initialValue: model)
        self._gramsText = State(initialValue: MacroFormat.oneDecimal(model.currentGrams(for: item)))
    }

    var body: some View {
        VStack(spacing: 0) {
            AddFoodSheetHeader(
                title: item.displayName,
                leading: .back { handleBack() },
                doneTitle: "Add",
                doneIdentifier: "addFoodSheet.amountOne.add",
                doneEnabled: vm.isValid(item) && !vm.saving,
                onDone: handleAdd
            )
            ScrollView {
                VStack(spacing: 0) {
                    eyebrow("How much are you eating this time?")
                    gramsCard
                    if let chips = vm.commonServingGrams(for: item) {
                        commonServingsRow(chips)
                            .padding(.top, 12)
                    }
                    eyebrow("This serving")
                    servingCard
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 24)
            }
            .scrollDismissesKeyboard(.interactively)
            .scrollIndicators(.hidden)
            .safeAreaInset(edge: .bottom) {
                KeyboardDismissButton(visible: gramsFocused, onTap: dismissKeyboard)
            }
        }
        .background(tapDismissLayer)
        .toolbar(.hidden, for: .navigationBar)
        .sensoryFeedback(.warning, trigger: invalidPulseCount)
        .onChange(of: vm.gramsText[item.id]) { _, newValue in
            let resolved = Double(newValue ?? "") ?? 0
            if (Double(gramsText) ?? -1) != resolved {
                gramsText = resolved == 0 ? "" : MacroFormat.oneDecimal(resolved)
            }
        }
        .alert("That's a large portion", isPresented: softCapBinding) {
            Button("OK", role: .cancel) { invalidPulseCount += 1 }
        } message: {
            Text("Capped at \(MacroFormat.oneDecimal(CartCommitViewModel.softCapGrams)) g.")
        }
        .alert("Couldn't add to the diary", isPresented: commitErrorBinding) {
            Button("OK", role: .cancel) {}
        } message: {
            if let message = vm.commitError?.errorDescription {
                Text(message)
            }
        }
        .onAppear {
            Self.logger.info("[AddFood] AmountOneView.appear meal=\(meal.rawValue, privacy: .public)")
        }
        .onDisappear {
            Self.logger.info("[AddFood] AmountOneView.disappear")
        }
    }

    private var gramsCard: some View {
        CaloriesCardSurface(padding: 20) {
            VStack(spacing: 0) {
                HStack(spacing: 10) {
                    stepperButton(decrement: true, identifier: "addFoodSheet.amountOne.stepperMinus") {
                        vm.adjustGrams(item, by: -10)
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
                        kerning: -1.2,
                        accessibilityIdentifier: "addFoodSheet.amountOne.field",
                        accessibilityLabel: "Amount"
                    ) { vm.setGramsFromText(item, Double($0) ?? 0) }
                        .frame(maxWidth: .infinity)
                    stepperButton(decrement: false, identifier: "addFoodSheet.amountOne.stepperPlus") {
                        vm.adjustGrams(item, by: 10)
                    }
                }
                Text(MacroFormat.unitLong(isLiquid: item.isLiquid))
                    .font(AppFont.caption1)
                    .kerning(0.4)
                    .foregroundStyle(AppColor.textTertiary)
                    .frame(maxWidth: .infinity)
                    .padding(.top, 4)
                    .accessibilityIdentifier("addFoodSheet.amountOne.unitLabel")
            }
        }
    }

    private func commonServingsRow(_ chips: [Double]) -> some View {
        HStack(spacing: 10) {
            ForEach(Array(servingChips(chips).enumerated()), id: \.offset) { _, chip in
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

    private var servingCard: some View {
        CaloriesCardSurface(padding: 0) {
            VStack(spacing: 0) {
                HStack(spacing: 12) {
                    Image(systemName: "flame.fill")
                        .font(.system(size: 18))
                        .foregroundStyle(AppColor.accentCalories)
                    Text("Total calories")
                        .font(AppFont.subhead)
                        .kerning(-0.24)
                        .foregroundStyle(AppColor.textPrimary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Text(KcalFormat.plain(vm.scaledKcal(for: item)))
                        .font(AppFont.mealKcal)
                        .foregroundStyle(AppColor.textPrimary)
                        .contentTransition(.numericText(value: Double(KcalFormat.rounded(vm.scaledKcal(for: item)))))
                        .animation(
                            AppMotion.ease(duration: AppMotion.Duration.segmentedThumb),
                            value: KcalFormat.rounded(vm.scaledKcal(for: item))
                        )
                    Text("kcal")
                        .font(AppFont.kcalUnitSmall)
                        .foregroundStyle(AppColor.textTertiary)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 14)
                if hasMacros {
                    HairlineSeparator()
                    macroRow
                        .padding(.horizontal, 16)
                        .padding(.vertical, 14)
                }
            }
        }
        .accessibilityIdentifier("addFoodSheet.amountOne.preview")
    }

    private var macroRow: some View {
        let macros = vm.scaledMacros(for: item)
        return HStack(spacing: 0) {
            macroColumn(tint: AppColor.accentProtein, label: "Protein", value: macros.p)
            macroColumn(tint: AppColor.accentFat, label: "Fat", value: macros.f)
            macroColumn(tint: AppColor.accentCarbs, label: "Carbs", value: macros.c)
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

    private var hasMacros: Bool {
        let per100 = item.per100g
        return (per100.p + per100.f + per100.c) > 0
    }

    private var tapDismissLayer: some View {
        SheetBackground()
            .ignoresSafeArea()
            .contentShape(Rectangle())
            .onTapGesture { dismissKeyboard() }
    }

    private struct ServingChip {
        let label: String
        let grams: Double
    }

    private func servingChips(_ grams: [Double]) -> [ServingChip] {
        zip(["0.5×", "1×", "2×"], grams).map { ServingChip(label: $0.0, grams: $0.1) }
    }

    private var softCapBinding: Binding<Bool> {
        Binding(
            get: { vm.showsSoftCapToast },
            set: { vm.showsSoftCapToast = $0 }
        )
    }

    private var commitErrorBinding: Binding<Bool> {
        Binding(
            get: { vm.commitError != nil },
            set: { if !$0 { vm.commitError = nil } }
        )
    }

    private func stepperButton(
        decrement: Bool,
        identifier: String,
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
        .accessibilityLabel(decrement ? "Decrease grams by 10" : "Increase grams by 10")
        .accessibilityIdentifier(identifier)
    }

    private func eyebrow(_ text: String) -> some View {
        Text(text)
            .font(AppFont.eyebrow)
            .kerning(0.6)
            .textCase(.uppercase)
            .foregroundStyle(AppColor.textSecondary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 4)
            .padding(.top, 16)
            .padding(.bottom, 8)
    }

    private func handleServingTap(grams: Double) {
        Self.logger.info("[AddFood] AmountOneView.serving tap grams=\(grams, privacy: .public)")
        vm.setGrams(item, grams)
    }

    private func dismissKeyboard() {
        UIApplication.shared.sendAction(
            #selector(UIResponder.resignFirstResponder),
            to: nil,
            from: nil,
            for: nil
        )
    }

    private func handleAdd() {
        guard !vm.saving else { return }
        dismissKeyboard()
        Self.logger.info("[AddFood] AmountOneView.add tap meal=\(meal.rawValue, privacy: .public)")
        Task {
            let committed = await vm.commit(uid: uid)
            if committed {
                onCommitted()
            }
        }
    }

    private func handleBack() {
        dismissKeyboard()
        guard !route.isEmpty else {
            dismiss()
            return
        }
        route.removeLast()
    }
}
