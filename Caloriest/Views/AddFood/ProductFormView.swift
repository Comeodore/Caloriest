import SwiftUI

struct ProductFormView: View {

    private enum Step {
        case details
        case numbers
    }

    private enum Field: CaseIterable {
        case name
        case brand
        case servingSize
        case kcal
        case protein
        case fat
        case carbs
    }

    private static let focusAfterPush: Duration = .milliseconds(520)

    let uid: String
    let onSaved: (SavedProduct) -> Void
    let onLeave: () -> Void
    let onClose: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var vm: ProductFormViewModel
    @State private var step: Step = .details
    @State private var focusedField: Field?
    @State private var saysWhatIsMissing = false
    @State private var doubt: FoodNumbersCheck.Doubt?
    @State private var asksBeforeDiscard = false
    @State private var closesAfterDiscard = false
    @State private var asksAboutPastEntries = false

    init(
        prefill: ProductPrefill,
        uid: String,
        onSaved: @escaping (SavedProduct) -> Void,
        onLeave: @escaping () -> Void,
        onClose: @escaping () -> Void
    ) {
        self.uid = uid
        self.onSaved = onSaved
        self.onLeave = onLeave
        self.onClose = onClose
        self._vm = State(initialValue: ProductFormViewModel(prefill: prefill))
    }

    init(
        editing food: Food,
        foodId: String,
        uid: String,
        onSaved: @escaping (SavedProduct) -> Void,
        onClose: @escaping () -> Void
    ) {
        self.uid = uid
        self.onSaved = onSaved
        self.onLeave = onClose
        self.onClose = onClose
        self._vm = State(initialValue: ProductFormViewModel(editing: food, foodId: foodId))
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            ZStack {
                switch step {
                case .details:
                    page { detailsPage }
                        .transition(pageTransition(edge: .leading))
                case .numbers:
                    page { numbersPage }
                        .transition(pageTransition(edge: .trailing))
                }
            }
            .formBottomBar(isShown: focusedField != nil) { keyboardBar }
        }
        .background(tapDismissLayer)
        .toolbar(.hidden, for: .navigationBar)
        .task { await focusName() }
        .asksBeforeClosing(vm.hasUnsavedWork) { askBeforeDiscard(closing: true) }
        .alert(vm.isEditing ? "Discard your changes?" : "Discard this product?", isPresented: $asksBeforeDiscard) {
            Button("Keep editing", role: .cancel) {}
            Button("Discard", role: .destructive, action: handleDiscard)
        } message: {
            Text(vm.isEditing ? "The product will stay as it was." : "What you entered will be lost.")
        }
        .alert("Are these numbers right?", isPresented: doubtBinding, presenting: doubt) { _ in
            Button("Save anyway") { confirmPastEntries() }
            Button("Change", role: .cancel) {}
        } message: { doubt in
            Text(explanation(of: doubt))
        }
        .alert("Update past entries too?", isPresented: $asksAboutPastEntries) {
            Button("Keep past entries") { saveProduct(updatesPastEntries: false) }
            Button("Update past entries") { saveProduct(updatesPastEntries: true) }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("The new values count from now on. Past entries keep their old values unless you update them.")
        }
        .alert("Couldn't save the product", isPresented: $vm.saveFailed) {
            Button("OK", role: .cancel) {}
        } message: {
            Text("Nothing was lost. Please try again.")
        }
    }

    private var header: some View {
        SheetHeader(
            title: title,
            subtitle: step == .numbers ? vm.details.name.trimmedNonEmpty : nil,
            leading: vm.isEditing && step == .details ? .cancel(onTap: handleBack) : .back(onTap: handleBack),
            ctaTitle: leadsToNumbers ? String(localized: "Next") : String(localized: "Save"),
            ctaEnabled: blockingProblem == nil && !vm.saving,
            animatesCtaColor: true,
            onCta: handleCta,
            onBlockedCta: handleBlockedCta
        )
    }

    private var title: String {
        if step == .numbers { return String(localized: "Nutrition") }
        return vm.isEditing ? String(localized: "Edit product") : String(localized: "Create product")
    }

    private var leadsToNumbers: Bool {
        !vm.isEditing && step == .details
    }

    private var blockingProblem: ProductFormViewModel.Problem? {
        guard leadsToNumbers else { return vm.problem }
        return vm.problem == .noName ? .noName : nil
    }

    private func page(@ViewBuilder content: () -> some View) -> some View {
        ScrollView {
            VStack(spacing: 0) {
                content()
            }
            .padding(.horizontal, 16)
            .padding(.top, 14)
            .padding(.bottom, 24)
        }
        .scrollBounceBehavior(.basedOnSize)
        .scrollDismissesKeyboard(.interactively)
        .scrollIndicators(.hidden)
    }

    private func pageTransition(edge: Edge) -> AnyTransition {
        reduceMotion ? .opacity : .move(edge: edge).combined(with: .opacity)
    }

    @ViewBuilder private var detailsPage: some View {
        detailsCard
        footnote(vm.isEditing ? String(localized: "A new name or brand changes past entries too.") : nil)
        if vm.isEditing {
            nutritionRow
                .padding(.top, 16)
        }
    }

    @ViewBuilder private var numbersPage: some View {
        basisPicker
        numbersCard
        footnote(String(localized: "Only calories are required."))
    }

    private var detailsCard: some View {
        CaloriesCardSurface(padding: 0) {
            VStack(spacing: 0) {
                QuickAddNameField(
                    text: $vm.details.name,
                    placeholder: String(localized: "Name"),
                    isFocused: focus(.name),
                    returnKey: .next,
                    onReturn: focusNext
                )
                .frame(maxWidth: .infinity, minHeight: 52)
                .padding(.horizontal, 16)
                HairlineSeparator()
                QuickAddNameField(
                    text: $vm.details.brand,
                    placeholder: String(localized: "Brand (optional)"),
                    isFocused: focus(.brand),
                    returnKey: vm.isEditing ? .done : .next,
                    onReturn: handleBrandReturn
                )
                .frame(maxWidth: .infinity, minHeight: 52)
                .padding(.horizontal, 16)
                HairlineSeparator()
                HStack(spacing: 12) {
                    Text("Measured in")
                        .font(AppFont.subhead)
                        .foregroundStyle(AppColor.textPrimary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Picker("Measured in", selection: $vm.details.isLiquid) {
                        Text("g").tag(false)
                        Text("ml").tag(true)
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    .frame(width: 120)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
                .frame(minHeight: 52)
            }
        }
    }

    private var nutritionRow: some View {
        CaloriesCardSurface(padding: 0) {
            Button {
                show(.numbers, focusing: nil)
            } label: {
                HStack(spacing: 8) {
                    Text("Nutrition")
                        .foregroundStyle(AppColor.textPrimary)
                    Spacer(minLength: 8)
                    Text(kcalPer100)
                        .monospacedDigit()
                        .foregroundStyle(AppColor.textSecondary)
                    Image(systemName: "chevron.right")
                        .font(AppFont.chipLabel.weight(.semibold))
                        .foregroundStyle(AppColor.textTertiary)
                }
                .font(AppFont.subhead)
                .padding(.horizontal, 16)
                .frame(minHeight: 52)
                .contentShape(Rectangle())
            }
            .buttonStyle(ListRowPressStyle())
        }
    }

    private var kcalPer100: String {
        let amount = NutritionBasis.amountLabel(grams: 100, isLiquid: vm.details.isLiquid)
        guard vm.problem != .noCalories, vm.problem != .noServingSize else { return String(localized: "— per \(amount)") }
        return String(localized: "\(KcalFormat.plain(vm.per100g.kcal)) kcal per \(amount)")
    }

    private var basisPicker: some View {
        Picker("The numbers are for", selection: basisBinding) {
            Text("Per \(NutritionBasis.amountLabel(grams: 100, isLiquid: vm.details.isLiquid))")
                .tag(ProductFormViewModel.Basis.hundred)
            Text("Per serving").tag(ProductFormViewModel.Basis.serving)
        }
        .pickerStyle(.segmented)
        .labelsHidden()
        .padding(.bottom, 10)
    }

    private var numbersCard: some View {
        CaloriesCardSurface(padding: 0) {
            VStack(spacing: 0) {
                if vm.basis == .serving {
                    ProductNumberRow(
                        tint: nil,
                        label: "Serving size",
                        text: Binding(get: { vm.details.servingSize }, set: vm.setServingSize),
                        isFocused: focus(.servingSize),
                        unit: LocalizedStringKey(MacroFormat.unitShort(isLiquid: vm.details.isLiquid)),
                        placeholder: "—"
                    )
                    .transition(.opacity)
                    HairlineSeparator()
                }
                ProductNumberRow(
                    tint: AppColor.accentCalories,
                    label: "Calories",
                    text: $vm.numbers.kcal,
                    isFocused: focus(.kcal),
                    unit: "kcal",
                    placeholder: "—"
                )
                HairlineSeparator()
                macroRow(tint: AppColor.accentProtein, label: "Protein", text: $vm.numbers.protein, field: .protein)
                HairlineSeparator()
                macroRow(tint: AppColor.accentFat, label: "Fat", text: $vm.numbers.fat, field: .fat)
                HairlineSeparator()
                macroRow(tint: AppColor.accentCarbs, label: "Carbs", text: $vm.numbers.carbs, field: .carbs)
            }
        }
    }

    private func macroRow(tint: Color, label: LocalizedStringKey, text: Binding<String>, field: Field) -> some View {
        ProductNumberRow(tint: tint, label: label, text: text, isFocused: focus(field), unit: "g", placeholder: "—")
    }

    private var keyboardBar: some View {
        HStack(spacing: 10) {
            if showsNext {
                Button(action: focusNext) {
                    Text("Next")
                        .font(AppFont.headline)
                        .foregroundStyle(AppColor.textPrimary)
                        .padding(.horizontal, 24)
                        .frame(height: 48)
                        .floatingSurface(Capsule())
                }
                .buttonStyle(.plain)
                .transition(.opacity)
            }
            Spacer(minLength: 0)
            HideKeyboardButton(onTap: dismissKeyboard)
        }
        .animation(AppMotion.ease(duration: AppMotion.Duration.segmentedThumb), value: showsNext)
    }

    private var showsNext: Bool {
        guard let focusedField, focusedField != .name, focusedField != .brand else { return false }
        return next(after: focusedField) != nil
    }

    private var shownProblem: String? {
        saysWhatIsMissing ? blockingProblem?.text : nil
    }

    private var basisBinding: Binding<ProductFormViewModel.Basis> {
        Binding(
            get: { vm.basis },
            set: { basis in
                withAnimation(AppMotion.ease) { vm.setBasis(basis) }
                if basis == .serving, vm.details.servingSize.isEmpty {
                    focusedField = .servingSize
                } else if focusedField == .servingSize {
                    focusedField = .kcal
                }
            }
        )
    }

    private var doubtBinding: Binding<Bool> {
        Binding(
            get: { doubt != nil },
            set: { if !$0 { doubt = nil } }
        )
    }

    private func explanation(of doubt: FoodNumbersCheck.Doubt) -> LocalizedStringKey {
        let share = vm.basisGrams / 100
        let amount = NutritionBasis.amountLabel(grams: vm.basisGrams, isLiquid: vm.details.isLiquid)
        let kcal = KcalFormat.plain(vm.per100g.kcal * share)
        switch doubt {
        case .moreThanPureFat:
            return "\(kcal) kcal in \(amount) is more than pure fat has (\(KcalFormat.plain(FoodNumbersCheck.pureFatKcal * share)) kcal)."
        case let .macrosOverHundred(grams):
            return "Protein, fat and carbs add up to \(Quantity.number(grams * share)) g, more than the \(amount) they are in."
        case let .caloriesDisagree(expectedKcal):
            return "These macros give about \(KcalFormat.plain(Double(expectedKcal) * share)) kcal, but you entered \(kcal) kcal."
        }
    }

    private var tapDismissLayer: some View {
        SheetBackground()
            .ignoresSafeArea()
            .contentShape(Rectangle())
            .onTapGesture { dismissKeyboard() }
    }

    private func footnote(_ note: String?) -> some View {
        ZStack(alignment: .topLeading) {
            if let text = shownProblem ?? note {
                Text(text)
                    .font(AppFont.footnote)
                    .foregroundStyle(shownProblem == nil ? AppColor.textSecondary : AppColor.destructive)
                    .padding(.horizontal, 4)
                    .padding(.top, 8)
                    .id(text)
                    .transition(.opacity)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .animation(AppMotion.ease(duration: AppMotion.Duration.recipeFocusRing), value: shownProblem)
    }

    private func focus(_ field: Field) -> Binding<Bool> {
        Binding(
            get: { focusedField == field },
            set: { isFocused in
                if isFocused {
                    focusedField = field
                } else if focusedField == field {
                    focusedField = nil
                }
            }
        )
    }

    private func next(after field: Field) -> Field? {
        let shown = Field.allCases.filter { $0 != .servingSize || vm.basis == .serving }
        return shown.firstIndex(of: field).flatMap { shown.dropFirst($0 + 1).first }
    }

    private func focusNext() {
        focusedField = focusedField.flatMap(next)
    }

    private func dismissKeyboard() {
        focusedField = nil
        UIApplication.shared.sendAction(
            #selector(UIResponder.resignFirstResponder),
            to: nil,
            from: nil,
            for: nil
        )
    }

    private func focusName() async {
        guard !vm.isEditing, (try? await Task.sleep(for: Self.focusAfterPush)) != nil else { return }
        guard step == .details, focusedField == nil else { return }
        focusedField = .name
    }

    private func show(_ page: Step, focusing field: Field?) {
        saysWhatIsMissing = false
        if let field {
            focusedField = field
        } else {
            dismissKeyboard()
        }
        withAnimation(AppMotion.standard(duration: AppMotion.Duration.onbFwd)) { step = page }
    }

    private func handleCta() {
        if leadsToNumbers {
            show(.numbers, focusing: .kcal)
        } else {
            handleSave()
        }
    }

    private func handleBrandReturn() {
        guard leadsToNumbers else {
            dismissKeyboard()
            return
        }
        if blockingProblem == nil {
            show(.numbers, focusing: .kcal)
        } else {
            handleBlockedCta()
        }
    }

    private func handleBlockedCta() {
        guard let problem = blockingProblem else { return }
        switch problem {
        case .noName: point(to: .name, on: .details)
        case .noServingSize: point(to: .servingSize, on: .numbers)
        case .noCalories: point(to: .kcal, on: .numbers)
        }
        saysWhatIsMissing = true
    }

    private func point(to field: Field, on page: Step) {
        if page == step {
            focusedField = field
        } else {
            show(page, focusing: field)
        }
    }

    private func handleSave() {
        dismissKeyboard()
        doubt = vm.doubt
        if doubt == nil {
            confirmPastEntries()
        }
    }

    private func confirmPastEntries() {
        if vm.asksAboutPastEntries {
            asksAboutPastEntries = true
        } else {
            saveProduct(updatesPastEntries: false)
        }
    }

    private func saveProduct(updatesPastEntries: Bool) {
        Task {
            guard let product = await vm.save(uid: uid, updatesPastEntries: updatesPastEntries) else { return }
            onSaved(product)
            onLeave()
        }
    }

    private func handleBack() {
        guard step == .details else {
            show(.details, focusing: focusedField == nil ? nil : .name)
            return
        }
        guard vm.hasUnsavedWork else {
            dismissKeyboard()
            onLeave()
            return
        }
        askBeforeDiscard(closing: false)
    }

    private func askBeforeDiscard(closing: Bool) {
        dismissKeyboard()
        closesAfterDiscard = closing
        asksBeforeDiscard = true
    }

    private func handleDiscard() {
        if closesAfterDiscard {
            onClose()
        } else {
            onLeave()
        }
    }
}
