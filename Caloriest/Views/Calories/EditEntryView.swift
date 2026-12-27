import SwiftUI

struct EditEntryView: View {

    let uid: String
    let onDelete: () -> Void

    @State private var vm: EditEntryViewModel
    @State private var gramsText: String = ""
    @State private var invalidPulseCount: Int = 0
    @State private var nameFocused = false
    @State private var brandFocused = false
    @State private var gramsFocused = true
    @State private var portionFocused = false
    @State private var asksBeforeDiscard = false
    @State private var hint: FormHint?
    @State private var editedProduct: Presented<Food>?
    @Environment(\.dismiss) private var dismiss

    init(entry: DiaryEntry, uid: String, onDelete: @escaping () -> Void) {
        self.uid = uid
        self.onDelete = onDelete
        let model = EditEntryViewModel(entry: entry)
        _vm = State(initialValue: model)
        _gramsText = State(initialValue: MacroFormat.oneDecimal(model.grams))
    }

    var body: some View {
        VStack(spacing: 0) {
            SheetHeader(
                title: vm.originalName.trimmedNonEmpty ?? String(localized: "Edit"),
                leading: .cancel(onTap: handleCancel),
                ctaTitle: String(localized: "Save"),
                ctaProblem: vm.problem,
                ctaIsBusy: vm.saving,
                onCta: handleCommit,
                onBlockedCta: handleBlockedSave
            )
            ScrollView {
                VStack(spacing: 0) {
                    SectionHeading("Amount")
                    amountCard
                    amountChoices
                    SectionHeading("In this amount")
                    AmountNutritionCard(macros: vm.computedMacros)
                    SectionHeading("Meal")
                    mealCard
                    if vm.canBeRenamed {
                        SectionHeading(vm.isProduct ? "Name and brand" : "Name")
                        detailsCard
                    }
                    if vm.showsPortionControls {
                        SectionHeading("Serving")
                        portionRow
                    }
                    if let product = vm.product {
                        editProductButton(product)
                    }
                    deleteButton
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 24)
                .padding(.top, 8)
                .animation(AppMotion.ease(duration: AppMotion.Duration.recipeRowInsert), value: vm.portionLoad)
            }
            .scrollDismissesKeyboard(.interactively)
            .scrollIndicators(.hidden)
            .edgeFade(top: EdgeFade.underHeader)
            .floatingBar(isShown: anyFieldFocused) { KeyboardBar(isTyping: true) }
        }
        .background(KeyboardDismissLayer(backdrop: SheetBackground()))
        .hintToast($hint)
        .task { await vm.loadPortion(uid: uid) }
        .sensoryFeedback(.warning, trigger: invalidPulseCount)
        .onChange(of: vm.grams) { _, newValue in
            if (Double(gramsText) ?? -1) != newValue {
                gramsText = newValue == 0 ? "" : MacroFormat.oneDecimal(newValue)
            }
        }
        .onChange(of: vm.showsSoftCapToast) { _, isShown in
            guard isShown else { return }
            hint = .largestAmount(isLiquid: vm.isLiquid)
            gramsText = MacroFormat.oneDecimal(vm.grams)
            invalidPulseCount += 1
            vm.showsSoftCapToast = false
        }
        .asksBeforeClosing(vm.hasUnsavedWork, onAttempt: askBeforeDiscard)
        .editsProduct($editedProduct, uid: uid, onSaved: vm.adopt)
        .discardAlert(message: "This entry will stay as it was.", isPresented: $asksBeforeDiscard) { dismiss() }
        .failureAlert("Couldn't save the changes", isPresented: $vm.saveError.isPresent())
    }

    private var mealCard: some View {
        CaloriesCardSurface(padding: 0) {
            Menu {
                Picker("Meal", selection: $vm.meal) {
                    ForEach(Meal.allCases) { meal in
                        Text(meal.displayName).tag(meal)
                    }
                }
            } label: {
                HStack(spacing: 8) {
                    Text(vm.meal.displayName)
                        .font(AppFont.body)
                        .foregroundStyle(AppColor.textPrimary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Image(systemName: "chevron.up.chevron.down")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(AppColor.textSecondary)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .frame(minHeight: 52)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
    }

    private var detailsCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            CaloriesCardSurface(padding: 0) {
                VStack(spacing: 0) {
                    QuickAddNameField(text: $vm.name, placeholder: namePlaceholder, isFocused: $nameFocused)
                        .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
                        .padding(.horizontal, 16)
                    if vm.isProduct {
                        HairlineSeparator()
                        QuickAddNameField(text: $vm.brand, placeholder: String(localized: "Brand (optional)"), isFocused: $brandFocused)
                            .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
                            .padding(.horizontal, 16)
                    }
                }
            }
            Text(vm.isProduct ? "A new name or brand changes past entries too." : "A new name changes the recipe and past entries too.")
                .font(AppFont.footnote)
                .foregroundStyle(AppColor.textSecondary)
                .padding(.horizontal, 4)
        }
    }

    private var namePlaceholder: String {
        vm.isProduct ? String(localized: "Product name") : String(localized: "Recipe name")
    }

    private func editProductButton(_ product: Food) -> some View {
        CaloriesCardSurface(padding: 0) {
            Button {
                Keyboard.dismiss()
                editedProduct = Presented(product)
            } label: {
                HStack(spacing: 8) {
                    VStack(alignment: .leading, spacing: 1) {
                        Text("Edit product")
                            .font(AppFont.body)
                            .foregroundStyle(AppColor.textPrimary)
                        Text("Calories, protein, fat and carbs")
                            .font(AppFont.footnote)
                            .foregroundStyle(AppColor.textSecondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    Image(systemName: "chevron.right")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(AppColor.textTertiary)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .frame(minHeight: 52)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
        .padding(.top, 16)
    }

    private var deleteButton: some View {
        CaloriesCardSurface(padding: 0) {
            Button(action: handleDelete) {
                Text("Delete")
                    .font(AppFont.body)
                    .foregroundStyle(AppColor.destructive)
                    .frame(maxWidth: .infinity, minHeight: 52)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
        .padding(.top, 28)
    }

    private var amountCard: some View {
        AmountCard(
            text: $gramsText,
            isFocused: $gramsFocused,
            isLiquid: vm.isLiquid,
            onChange: { vm.setGramsFromText(Double($0) ?? 0) },
            onStep: vm.step
        )
    }

    @ViewBuilder
    private var amountChoices: some View {
        if vm.committedPortion != nil || vm.packageGrams != nil {
            PortionChipsRow(
                serving: vm.committedPortion.map { vm.resolvedPortion ?? $0 },
                packageGrams: vm.packageGrams,
                isLiquid: vm.isLiquid,
                onSelect: vm.setGrams
            )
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

    private var anyFieldFocused: Bool {
        nameFocused || brandFocused || gramsFocused || portionFocused
    }

    private var portionTextBinding: Binding<String> {
        Binding(
            get: { vm.portionText },
            set: { vm.setPortionText($0) }
        )
    }

    private func handlePortionCommit() {
        let clamped = withAnimation(AppMotion.ease(duration: AppMotion.Duration.segmentedThumb)) {
            vm.commitPortionText()
        }
        if clamped {
            invalidPulseCount += 1
        }
    }

    private func handleCancel() {
        guard vm.hasUnsavedWork else {
            Keyboard.dismiss()
            dismiss()
            return
        }
        askBeforeDiscard()
    }

    private func askBeforeDiscard() {
        Keyboard.dismiss()
        asksBeforeDiscard = true
    }

    private func handleBlockedSave() {
        if vm.hasAmount {
            nameFocused = true
        } else {
            gramsFocused = true
        }
    }

    private func handleDelete() {
        Keyboard.dismiss()
        onDelete()
        dismiss()
    }

    private func handleCommit() {
        guard !vm.saving else { return }
        Keyboard.dismiss()
        Task {
            let didCommit = await vm.commit(uid: uid)
            if didCommit {
                dismiss()
            }
        }
    }
}
