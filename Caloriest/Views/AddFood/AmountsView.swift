import SwiftUI

struct AmountsView: View {

    let items: [CartItem]
    let meal: Meal
    let uid: String
    let day: CalendarDay
    @Binding var route: [AddSheetRoute]
    let onCommitted: () -> Void

    @State private var vm: CartCommitViewModel
    @State private var invalidPulseCount: Int = 0
    @State private var focusedItemId: String?
    @Environment(\.dismiss) private var dismiss
    @Environment(DayClock.self) private var dayClock

    init(
        items: [CartItem],
        meal: Meal,
        uid: String,
        day: CalendarDay,
        route: Binding<[AddSheetRoute]>,
        onCommitted: @escaping () -> Void
    ) {
        self.items = items
        self.meal = meal
        self.uid = uid
        self.day = day
        self._route = route
        self.onCommitted = onCommitted
        self._vm = State(initialValue: CartCommitViewModel(items: items, meal: meal, day: day))
        self._focusedItemId = State(initialValue: items.first { !$0.isFixedRecipe }?.id)
    }

    var body: some View {
        VStack(spacing: 0) {
            SheetHeader(
                title: String(localized: "Amounts"),
                subtitle: dayClock.caption(for: day),
                leading: .back { handleBack() }
            )
            ScrollView {
                VStack(spacing: 0) {
                    GlassSurface(radius: Radius.listGroupCard, padding: 0) {
                        VStack(spacing: 0) {
                            ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                                AmountRow(
                                    item: item,
                                    text: bindingFor(item),
                                    focused: focusBinding(item),
                                    kcal: vm.scaledKcal(for: item)
                                )
                                .hairlineBelow(index < items.count - 1)
                            }
                        }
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
                    isTyping: focusedItemId != nil,
                    onHideKeyboard: dismissKeyboard,
                    onAdd: handleConfirm,
                    onBlockedTap: handleBlockedAdd
                )
            }
        }
        .background(tapDismissLayer)
        .toolbar(.hidden, for: .navigationBar)
        .sensoryFeedback(.warning, trigger: invalidPulseCount)
        .largestAmountAlert(isPresented: softCapBinding, isLiquid: items.allSatisfy(\.isLiquid)) { invalidPulseCount += 1 }
        .alert("Couldn't add to the diary", isPresented: commitErrorBinding) {
            Button("OK", role: .cancel) {}
        } message: {
            if let message = vm.commitError?.errorDescription {
                Text(message)
            }
        }
    }

    private func bindingFor(_ item: CartItem) -> Binding<String> {
        Binding(
            get: { vm.gramsText[item.id] ?? "" },
            set: { vm.setGramsText(item, raw: $0) }
        )
    }

    private func focusBinding(_ item: CartItem) -> Binding<Bool> {
        Binding(
            get: { focusedItemId == item.id },
            set: {
                if $0 {
                    focusedItemId = item.id
                } else if focusedItemId == item.id {
                    focusedItemId = nil
                }
            }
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

    private var tapDismissLayer: some View {
        SheetBackground()
            .ignoresSafeArea()
            .contentShape(Rectangle())
            .onTapGesture { dismissKeyboard() }
    }

    private func dismissKeyboard() {
        focusedItemId = nil
        UIApplication.shared.sendAction(
            #selector(UIResponder.resignFirstResponder),
            to: nil,
            from: nil,
            for: nil
        )
    }

    private func handleConfirm() {
        guard vm.canCommit, !vm.saving else { return }
        dismissKeyboard()
        Task {
            let committed = await vm.commit(uid: uid)
            if committed {
                onCommitted()
            }
        }
    }

    private func handleBlockedAdd() {
        focusedItemId = vm.blockedItem?.id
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

private struct AmountRow: View {

    let item: CartItem
    @Binding var text: String
    @Binding var focused: Bool
    let kcal: Double

    var body: some View {
        HStack(alignment: .center, spacing: 10) {
            thumb
            names
            amountControl
            kcalLabel
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
    }

    private var names: some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(item.displayName)
                .font(AppFont.rowTitle)
                .kerning(-0.24)
                .foregroundStyle(AppColor.textPrimary)
                .lineLimit(2)
                .truncationMode(.tail)
            if let brand = item.brand, !brand.isEmpty {
                Text(brand)
                    .font(AppFont.caption1)
                    .foregroundStyle(AppColor.textTertiary)
                    .lineLimit(1)
            }
            if item.isEstimate {
                GeminiEstimateLabel()
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private var thumb: some View {
        switch item {
        case let .food(food):
            FoodEmojiChip(imageURL: food.imageURL, emoji: food.emoji)
        case let .recipe(dish, _):
            FoodEmojiChip.recipe(imageURL: dish.imageURL, emoji: dish.emoji)
        }
    }

    @ViewBuilder
    private var amountControl: some View {
        if item.isFixedRecipe {
            Text("Whole recipe")
                .font(AppFont.footnote)
                .foregroundStyle(AppColor.textSecondary)
        } else {
            NumericChipField(
                text: $text,
                isFocused: $focused,
                maxIntDigits: NutritionLimits.portionTypedDigits,
                precision: 1,
                font: AppUIFont.amountField,
                unit: MacroFormat.unitShort(isLiquid: item.isLiquid),
                unitFont: UIFont.systemFont(ofSize: 13),
                selectsTextOnFocus: true,
                placeholder: "0",
                cornerRadius: 9,
                horizontalPadding: 10,
                verticalPadding: 6
            )
        }
    }

    private var kcalLabel: some View {
        HStack(spacing: 2) {
            Text(KcalFormat.plain(kcal))
                .font(.system(size: 15, weight: .semibold, design: .rounded).monospacedDigit())
                .foregroundStyle(AppColor.textPrimary)
                .contentTransition(.numericText(value: kcal))
                .animation(AppMotion.ease(duration: AppMotion.Duration.segmentedThumb), value: kcal.wholeNumber)
                .frame(minWidth: kcalNumberWidth, alignment: .trailing)
            Text("kcal")
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(AppColor.textTertiary)
        }
    }

    private var kcalNumberWidth: CGFloat {
        let measured = ("8888" as NSString)
            .size(withAttributes: [.font: AppUIFont.macroField])
            .width
        return ceil(measured)
    }
}
