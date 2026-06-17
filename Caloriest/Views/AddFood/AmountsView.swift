import CaloriestShared
import OSLog
import SwiftUI

struct AmountsView: View {

    private static let logger: Logger = .caloriest(.addFood)

    let items: [CartItem]
    let meal: Meal
    let uid: String
    let day: CalendarDay
    @Binding var route: [AddSheetRoute]
    let onCommitted: () -> Void

    @State private var vm: CartCommitViewModel
    @State private var invalidPulseCount: Int = 0
    @Environment(\.dismiss) private var dismiss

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
    }

    var body: some View {
        VStack(spacing: 0) {
            AddFoodSheetHeader(
                title: "Amounts",
                leading: .back { handleBack() },
                doneTitle: "",
                doneEnabled: false
            ) {}
            ScrollView {
                VStack(spacing: 0) {
                    eyebrow("Amount in this meal")
                    GlassSurface(radius: Radius.listGroupCard, padding: 0) {
                        VStack(spacing: 0) {
                            ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                                AmountRow(
                                    item: item,
                                    text: bindingFor(item),
                                    kcal: vm.scaledKcal(for: item)
                                )
                                .hairlineBelow(index < items.count - 1)
                            }
                        }
                    }
                    summaryLine
                    primaryButton
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 24)
            }
            .scrollDismissesKeyboard(.interactively)
            .scrollIndicators(.hidden)
        }
        .background(tapDismissLayer)
        .toolbar(.hidden, for: .navigationBar)
        .sensoryFeedback(.warning, trigger: invalidPulseCount)
        .alert("That's a large portion", isPresented: softCapBinding) {
            Button("OK", role: .cancel) { invalidPulseCount += 1 }
        } message: {
            Text("Capped at \(CartCommitViewModel.softCapGrams) g.")
        }
        .alert("Couldn't add to the diary", isPresented: commitErrorBinding) {
            Button("OK", role: .cancel) {}
        } message: {
            if let message = vm.commitError?.errorDescription {
                Text(message)
            }
        }
        .onAppear {
            Self.logger.info("[AddFood] AmountsView.appear meal=\(meal.rawValue, privacy: .public) items=\(items.count, privacy: .public)")
        }
        .onDisappear {
            Self.logger.info("[AddFood] AmountsView.disappear")
        }
    }

    private var summaryLine: some View {
        Text("\(items.count) \(items.count == 1 ? "item" : "items") · \(KcalFormat.plain(vm.totalKcal)) kcal total")
            .font(AppFont.footnote.monospacedDigit())
            .foregroundStyle(AppColor.textTertiary)
            .frame(maxWidth: .infinity, alignment: .trailing)
            .padding(.horizontal, 4)
            .padding(.top, 12)
    }

    private var primaryButton: some View {
        Button(action: handleConfirm) {
            HStack(spacing: 6) {
                CheckmarkIcon(size: 16, color: AppColor.textOnAccent)
                Text("Add to \(meal.displayName) · \(KcalFormat.plain(vm.totalKcal)) kcal")
                    .font(AppFont.headline)
                    .kerning(-0.4)
            }
            .foregroundStyle(AppColor.textOnAccent)
            .frame(maxWidth: .infinity)
            .frame(height: 52)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(canCommit ? AppColor.accentCta : AppColor.bgTint)
            )
            .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
        .buttonStyle(.plain)
        .disabled(!canCommit)
        .padding(.top, 18)
        .accessibilityIdentifier("addFoodSheet.amounts.confirm")
    }

    private var canCommit: Bool {
        vm.canCommit && !vm.saving
    }

    private func bindingFor(_ item: CartItem) -> Binding<String> {
        Binding(
            get: { vm.gramsText[item.id] ?? "" },
            set: { vm.setGramsText(item, raw: $0) }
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

    private func eyebrow(_ text: String) -> some View {
        Text(text)
            .font(AppFont.eyebrow)
            .kerning(0.6)
            .textCase(.uppercase)
            .foregroundStyle(AppColor.textSecondary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 4)
            .padding(.top, 10)
            .padding(.bottom, 8)
    }

    private func dismissKeyboard() {
        UIApplication.shared.sendAction(
            #selector(UIResponder.resignFirstResponder),
            to: nil,
            from: nil,
            for: nil
        )
    }

    private func handleConfirm() {
        guard canCommit else { return }
        dismissKeyboard()
        Self.logger.info("[AddFood] AmountsView.confirm tap items=\(items.count, privacy: .public)")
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

private struct AmountRow: View {

    let item: CartItem
    @Binding var text: String
    let kcal: Double

    var body: some View {
        HStack(alignment: .center, spacing: 10) {
            thumb
            VStack(alignment: .leading, spacing: 1) {
                Text(item.displayName)
                    .font(AppFont.rowTitle)
                    .kerning(-0.24)
                    .foregroundStyle(AppColor.textPrimary)
                    .lineLimit(1)
                    .truncationMode(.tail)
                if let brand = item.brand, !brand.isEmpty {
                    Text(brand)
                        .font(AppFont.caption1)
                        .foregroundStyle(AppColor.textTertiary)
                        .lineLimit(1)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            amountControl
            kcalLabel
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
    }

    @ViewBuilder
    private var thumb: some View {
        switch item {
        case let .food(food):
            FoodEmojiChip(emoji: food.emoji, foodId: nil, name: food.name, size: 36, radius: 9)
        case let .recipe(dish, _):
            RecipeEmojiChip(emoji: dish.emoji, size: 36, radius: 9)
        }
    }

    @ViewBuilder
    private var amountControl: some View {
        if item.isFixedRecipe {
            Text("1 portion")
                .font(.system(size: 13.5, weight: .regular, design: .default))
                .kerning(-0.1)
                .foregroundStyle(AppColor.textSecondary)
        } else {
            HStack(spacing: 3) {
                TextField("—", text: $text)
                    .font(.system(size: 16, weight: .semibold, design: .rounded).monospacedDigit())
                    .foregroundStyle(AppColor.textPrimary)
                    .multilineTextAlignment(.trailing)
                    .keyboardType(.decimalPad)
                    .frame(width: 46)
                    .accessibilityLabel("Amount for \(item.displayName)")
                    .accessibilityIdentifier("addFoodSheet.amounts.field.\(item.id)")
                    .onChange(of: text) { _, newValue in
                        let sanitized = sanitize(newValue)
                        if sanitized != newValue { text = sanitized }
                    }
                Text(MacroFormat.unitShort(isLiquid: item.isLiquid))
                    .font(AppFont.footnote)
                    .foregroundStyle(AppColor.textSecondary)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .fill(AppColor.bgTint)
            )
        }
    }

    private var kcalLabel: some View {
        HStack(spacing: 2) {
            Text(KcalFormat.plain(kcal))
                .font(.system(size: 15, weight: .semibold, design: .rounded).monospacedDigit())
                .foregroundStyle(AppColor.textPrimary)
            Text("kcal")
                .font(.system(size: 11, weight: .medium, design: .default))
                .foregroundStyle(AppColor.textTertiary)
        }
        .frame(minWidth: 56, alignment: .trailing)
    }

    private func sanitize(_ raw: String) -> String {
        let normalized = raw.replacingOccurrences(of: ",", with: ".")
        let allowed = normalized.filter { $0.isNumber || $0 == "." }
        if let dotIndex = allowed.firstIndex(of: ".") {
            let head = String(allowed[..<dotIndex]).digitsOnly.prefix(5)
            let tail = String(allowed[allowed.index(after: dotIndex)...]).digitsOnly.prefix(1)
            return String(head) + "." + String(tail)
        }
        return String(allowed.digitsOnly.prefix(5))
    }
}
