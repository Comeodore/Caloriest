import SwiftUI

struct AmountOneView: View {

    let item: CartItem
    let meal: Meal
    let uid: String
    let day: CalendarDay
    let opensTheSheet: Bool
    @Binding var route: [AddSheetRoute]
    let onCommitted: () -> Void

    @State private var vm: CartCommitViewModel
    @State private var gramsText: String
    @State private var invalidPulseCount: Int = 0
    @State private var gramsFocused: Bool
    @State private var portionFocused = false
    @Environment(\.dismiss) private var dismiss
    @Environment(DayClock.self) private var dayClock

    init(
        item: CartItem,
        meal: Meal,
        uid: String,
        day: CalendarDay,
        opensTheSheet: Bool = false,
        route: Binding<[AddSheetRoute]>,
        onCommitted: @escaping () -> Void
    ) {
        self.item = item
        self.meal = meal
        self.uid = uid
        self.day = day
        self.opensTheSheet = opensTheSheet
        self._route = route
        self.onCommitted = onCommitted
        let model = CartCommitViewModel(items: [item], meal: meal, day: day)
        self._vm = State(initialValue: model)
        self._gramsText = State(initialValue: MacroFormat.oneDecimal(model.currentGrams(for: item)))
        self._gramsFocused = State(initialValue: !item.isFixedRecipe)
    }

    var body: some View {
        VStack(spacing: 0) {
            SheetHeader(
                title: item.displayName,
                subtitle: dayClock.caption(for: day),
                leading: opensTheSheet ? .cancel(onTap: handleBack) : .back(onTap: handleBack)
            )
            ScrollView {
                VStack(spacing: 0) {
                    SectionHeading("Amount")
                    if item.isFixedRecipe {
                        wholeRecipeCard
                    } else {
                        amountCard
                        amountChoices
                    }
                    SectionHeading("In this amount")
                    if item.isEstimate {
                        GeminiEstimateLabel()
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, 4)
                            .padding(.bottom, 8)
                    }
                    AmountNutritionCard(macros: vm.scaledMacros(for: item))
                    if showsPortionRow {
                        SectionHeading("Serving")
                        portionRow
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 24)
            }
            .scrollDismissesKeyboard(.interactively)
            .scrollIndicators(.hidden)
            .formBottomBar {
                AddToMealBar(
                    meal: meal,
                    kcal: vm.totalKcal,
                    problem: vm.problem,
                    isSaving: vm.saving,
                    isTyping: anyFieldFocused,
                    onHideKeyboard: dismissKeyboard,
                    onAdd: handleAdd,
                    onBlockedTap: handleBlockedAdd
                )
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
        .largestAmountAlert(isPresented: softCapBinding, isLiquid: item.isLiquid) { invalidPulseCount += 1 }
        .alert("Couldn't add to the diary", isPresented: commitErrorBinding) {
            Button("OK", role: .cancel) {}
        } message: {
            if let message = vm.commitError?.errorDescription {
                Text(message)
            }
        }
    }

    private var amountCard: some View {
        AmountCard(
            text: $gramsText,
            isFocused: $gramsFocused,
            isLiquid: item.isLiquid,
            onChange: { vm.setGramsFromText(item, Double($0) ?? 0) },
            onStep: { vm.step($0, item) }
        )
    }

    private var wholeRecipeCard: some View {
        CaloriesCardSurface(padding: 16) {
            Text("Whole recipe")
                .font(AppFont.rowTitle)
                .foregroundStyle(AppColor.textPrimary)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var amountChoices: some View {
        PortionChipsRow(
            serving: vm.committedPortion(for: item).map { vm.portion(for: item) ?? $0 },
            offered: item.defaultGrams,
            packageGrams: item.packageGrams,
            isLiquid: item.isLiquid,
            onSelect: handleServingTap
        )
        .padding(.top, 12)
    }

    private var portionRow: some View {
        PortionEditRow(
            text: portionTextBinding,
            isFocused: $portionFocused,
            isLiquid: item.isLiquid,
            onCommit: handlePortionCommit
        )
    }

    private var showsPortionRow: Bool {
        if case .food = item { return true }
        return false
    }

    private var anyFieldFocused: Bool {
        gramsFocused || portionFocused
    }

    private var tapDismissLayer: some View {
        SheetBackground()
            .ignoresSafeArea()
            .contentShape(Rectangle())
            .onTapGesture { dismissKeyboard() }
    }

    private var portionTextBinding: Binding<String> {
        Binding(
            get: { vm.portionText[item.id] ?? "" },
            set: { vm.setPortionText(item, raw: $0) }
        )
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

    private func handleServingTap(grams: Double) {
        vm.setGrams(item, grams)
    }

    private func handlePortionCommit() {
        let clamped = withAnimation(AppMotion.ease(duration: AppMotion.Duration.segmentedThumb)) {
            vm.commitPortionText(item)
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

    private func handleAdd() {
        guard !vm.saving else { return }
        dismissKeyboard()
        Task {
            let committed = await vm.commit(uid: uid)
            if committed {
                onCommitted()
            }
        }
    }

    private func handleBlockedAdd() {
        gramsFocused = true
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
