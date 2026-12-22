import SwiftUI

struct EditEntryView: View {

    let entry: DiaryEntry
    let uid: String

    @State private var vm: EditEntryViewModel
    @State private var gramsText: String = ""
    @State private var invalidPulseCount: Int = 0
    @State private var nameFocused = false
    @State private var brandFocused = false
    @State private var gramsFocused = true
    @State private var portionFocused = false
    @State private var asksBeforeDiscard = false
    @State private var saysWhatIsMissing = false
    @State private var editedProduct: Food?
    @Environment(\.dismiss) private var dismiss
    @Environment(DiaryDeletionCoordinator.self) private var deletions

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
                title: vm.originalName.trimmedNonEmpty ?? String(localized: "Edit"),
                leading: .cancel(onTap: handleCancel),
                ctaTitle: String(localized: "Save"),
                ctaEnabled: vm.canSave && !vm.saving,
                onCta: handleCommit,
                onBlockedCta: handleBlockedSave
            )
            FormHintLine(hint: hint)
            ScrollView {
                VStack(spacing: 0) {
                    SectionHeading("Amount")
                    amountCard
                    amountChoices
                    SectionHeading("In this amount")
                    AmountNutritionCard(macros: vm.computedMacros)
                    SectionHeading("Meal")
                    mealCard
                    SectionHeading("Name and brand")
                    detailsCard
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
            .safeAreaInset(edge: .bottom) {
                KeyboardDismissButton(visible: anyFieldFocused, onTap: dismissKeyboard)
            }
        }
        .movesWithHint(hint)
        .background(tapOutsideDismissLayer)
        .task { await vm.loadPortion(uid: uid) }
        .sensoryFeedback(.warning, trigger: invalidPulseCount)
        .onChange(of: vm.grams) { _, newValue in
            if (Double(gramsText) ?? -1) != newValue {
                gramsText = newValue == 0 ? "" : MacroFormat.oneDecimal(newValue)
            }
        }
        .largestAmountAlert(isPresented: softCapBinding, isLiquid: vm.isLiquid) {}
        .asksBeforeClosing(vm.hasUnsavedWork, onAttempt: askBeforeDiscard)
        .editsProduct($editedProduct, uid: uid, onSaved: vm.adopt)
        .alert("Discard your changes?", isPresented: $asksBeforeDiscard) {
            Button("Keep editing", role: .cancel) {}
            Button("Discard", role: .destructive) { dismiss() }
        } message: {
            Text("This entry will stay as it was.")
        }
        .alert("Couldn't save the changes", isPresented: saveErrorBinding) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Nothing was lost. Please try again.")
        }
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
                    QuickAddNameField(text: $vm.name, placeholder: String(localized: "Product name"), isFocused: $nameFocused)
                        .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
                        .padding(.horizontal, 16)
                    HairlineSeparator()
                    QuickAddNameField(text: $vm.brand, placeholder: String(localized: "Brand (optional)"), isFocused: $brandFocused)
                        .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
                        .padding(.horizontal, 16)
                }
            }
            if vm.isProduct {
                Text("A new name or brand changes past entries too.")
                    .font(AppFont.footnote)
                    .foregroundStyle(AppColor.textSecondary)
                    .padding(.horizontal, 4)
            }
        }
    }

    private func editProductButton(_ product: Food) -> some View {
        CaloriesCardSurface(padding: 0) {
            Button {
                dismissKeyboard()
                editedProduct = product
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

    private var tapOutsideDismissLayer: some View {
        SheetBackground()
            .ignoresSafeArea()
            .contentShape(Rectangle())
            .onTapGesture {
                dismissKeyboard()
            }
    }

    private var hint: FormHint? {
        vm.problem.map { FormHint(text: $0, isProblem: saysWhatIsMissing) }
    }

    private var saveErrorBinding: Binding<Bool> {
        Binding(
            get: { vm.saveError != nil },
            set: { if !$0 { vm.saveError = nil } }
        )
    }

    private var softCapBinding: Binding<Bool> {
        Binding(
            get: { vm.showsSoftCapToast },
            set: { vm.showsSoftCapToast = $0 }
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

    private func dismissKeyboard() {
        UIApplication.shared.sendAction(
            #selector(UIResponder.resignFirstResponder),
            to: nil,
            from: nil,
            for: nil
        )
    }

    private func handleCancel() {
        guard vm.hasUnsavedWork else {
            dismissKeyboard()
            dismiss()
            return
        }
        askBeforeDiscard()
    }

    private func askBeforeDiscard() {
        dismissKeyboard()
        asksBeforeDiscard = true
    }

    private func handleBlockedSave() {
        guard !vm.saving else { return }
        saysWhatIsMissing = true
        if vm.hasAmount {
            nameFocused = true
        } else {
            gramsFocused = true
        }
    }

    private func handleDelete() {
        dismissKeyboard()
        withAnimation(AppMotion.ease(duration: AppMotion.Duration.rowCollapse)) {
            deletions.scheduleDeletion(
                of: entry,
                foodName: entry.name ?? "",
                repo: RepositoryFactory.diaryRepository(),
                uid: uid
            )
        }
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
