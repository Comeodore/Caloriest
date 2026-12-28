import SwiftUI

struct DailyTargetEditorView: View {

    let uid: String

    @State private var vm: DailyTargetEditorViewModel
    @State private var floorClampCount: Int = 0
    @State private var focusedField: DailyTargetEditorViewModel.Field?
    @State private var asksBeforeDiscard: Bool = false
    @State private var hint: FormHint?
    @Environment(\.dismiss) private var dismiss

    init(uid: String, viewModel: DailyTargetEditorViewModel) {
        self.uid = uid
        self._vm = State(initialValue: viewModel)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    calorieCard
                    macrosSection
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 48)
                .animation(AppMotion.ease, value: vm.isCalculated)
                .animation(AppMotion.ease, value: vm.calculatedForKg)
            }
            .scrollIndicators(.hidden)
            .scrollDismissesKeyboard(.interactively)
            .background(KeyboardDismissLayer(backdrop: SheetBackground()))
            .navigationTitle("Daily target")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { toolbarContent }
        }
        .hintToast($hint, over: .navigationBar)
        .hintOnProblem(limitProblem, in: $hint)
        .hintOnProblem(vm.saveFailed ? String(localized: "Couldn't save. Try again.") : nil, in: $hint)
        .sensoryFeedback(.warning, trigger: floorClampCount)
        .onChange(of: vm.floorClamped && !asksBeforeDiscard) { _, isToBeTold in
            if isToBeTold {
                floorClampCount += 1
                hint = .note(String(localized: "Raised to your safe minimum"))
                vm.floorClamped = false
            }
        }
        .asksBeforeClosing(vm.hasChanges) { asksBeforeDiscard = true }
        .discardAlert(message: "Your plan will stay as it was.", isPresented: $asksBeforeDiscard, onDiscard: close)
    }

    @ToolbarContentBuilder
    private var toolbarContent: some ToolbarContent {
        ToolbarItem(placement: .cancellationAction) {
            Button("Cancel") { handleCancel() }
        }
        ToolbarItem(placement: .confirmationAction) {
            SaveToolbarButton(
                problem: limitProblem ?? vm.problem?.text,
                isBusy: vm.saving,
                onProblem: focusFieldToFix,
                onSave: handleSave
            )
        }
    }

    private static let noValue = "\u{2014}"
    private static let calorieHeaderHeight: CGFloat = 28
    private static let calorieCaptionHeight: CGFloat = 20
    private static let maintenanceLineHeight: CGFloat = 18
    private static let kcalKerning: CGFloat = -1.4
    private static let pencilGap: CGFloat = 9
    private static let macroInsets = UIEdgeInsets(top: 8, left: 12, bottom: 8, right: 0)

    private var calorieCard: some View {
        CaloriesCardSurface(padding: 20) {
            VStack(spacing: 0) {
                calorieHeader
                calorieNumber
                    .padding(.top, 8)
                calorieCaption
                if let maintenanceKcal = vm.maintenanceKcal {
                    HairlineSeparator()
                        .padding(.top, 16)
                    maintenanceNote(maintenanceKcal)
                        .padding(.top, 14)
                }
            }
        }
    }

    private var calorieHeader: some View {
        HStack(spacing: 0) {
            Text("Daily calorie target")
                .eyebrowStyle()
            Spacer(minLength: 8)
            if let calculatedKcal = vm.calculatedKcalOnOffer {
                sourceButton("Use calculated \(Quantity.kcal(calculatedKcal))", action: handleUseCalculated)
            } else if let recalculationKg = vm.recalculationKg {
                sourceButton("Recalculate for \(Quantity.kilograms(recalculationKg))", action: handleRecalculate)
            } else if vm.isRecalculated {
                Text(vm.kcalBefore == vm.targetKcal ? "Same as before" : "Was \(Quantity.kcal(vm.kcalBefore))")
                    .font(AppFont.footnote)
                    .foregroundStyle(AppColor.textSecondary)
                    .transition(.opacity)
            }
        }
        .lineLimit(1)
        .minimumScaleFactor(0.8)
        .frame(height: Self.calorieHeaderHeight)
    }

    private func sourceButton(_ title: LocalizedStringKey, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(AppFont.inlineBadge)
                .foregroundStyle(AppColor.textLink)
                .contentShape(Rectangle().inset(by: -15))
        }
        .buttonStyle(.bordered)
        .buttonBorderShape(.capsule)
        .controlSize(.small)
        .tint(nil)
        .layoutPriority(1)
        .transition(.opacity)
    }

    private var kcalFont: UIFont {
        AppUIFont.measureNumber
    }

    private var kcalLineHeight: CGFloat {
        ceil(kcalFont.lineHeight)
    }

    private var editingKcal: Bool {
        focusedField == .calories
    }

    private var calorieNumber: some View {
        ZStack {
            AnimatedNumber(
                value: Double(vm.targetKcal),
                animation: AppMotion.countTween,
                font: Font(kcalFont),
                color: kcalColor,
                kerning: Self.kcalKerning
            ) { vm.targetKcal == 0 ? Self.noValue : KcalFormat.plain($0) }
                .frame(height: kcalLineHeight)
                .overlay(alignment: .trailing) {
                    PencilIcon()
                        .foregroundStyle(AppColor.textLink)
                        .alignmentGuide(.trailing) { $0[.leading] - Self.pencilGap }
                }
                .opacity(editingKcal ? 0 : 1)
                .allowsHitTesting(false)
            NumericTextField(
                text: kcalText,
                isFocused: $focusedField.holds(.calories),
                limit: .dailyKcal,
                font: kcalFont,
                textColor: UIColor(kcalColor),
                tintColor: UIColor(AppColor.accentSystem),
                alignment: .center,
                kerning: Self.kcalKerning,
                onChange: { _ in },
                onCommit: { vm.commitCalories() }
            )
            .frame(height: kcalLineHeight)
            .opacity(editingKcal ? 1 : 0)
            .allowsHitTesting(editingKcal)
        }
        .padding(.trailing, Self.pencilGap + PencilIcon.size + kcalFont.leadingInk(of: "0"))
        .frame(maxWidth: .infinity)
        .animation(AppMotion.ease(duration: AppMotion.Duration.recipeFocusRing), value: editingKcal)
        .contentShape(Rectangle())
        .onTapGesture { focusedField = .calories }
        .unredacted()
    }

    private var kcalText: Binding<String> {
        Binding(
            get: { vm.targetKcal == 0 ? "" : String(vm.targetKcal) },
            set: { vm.setTargetKcal(Int($0) ?? 0) }
        )
    }

    private var kcalColor: Color {
        kcalIsTooLarge ? AppColor.destructive : AppColor.textPrimary
    }

    private var calorieCaption: some View {
        Text(source)
            .font(AppFont.unitLabel)
            .foregroundStyle(AppColor.textSecondary)
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            .contentTransition(.opacity)
            .frame(height: Self.calorieCaptionHeight)
    }

    private var source: LocalizedStringKey {
        guard vm.isCalculated else { return "kcal a day · set by you" }
        return vm.calculatedForKg.map { "kcal a day · calculated for \(Quantity.kilograms($0))" }
            ?? "kcal a day · calculated from your plan"
    }

    private var kcalIsTooLarge: Bool {
        vm.targetKcal > DailyTargetEditorViewModel.maxKcal
    }

    private var limitProblem: String? {
        if kcalIsTooLarge { return NumericLimit.dailyKcal.message }
        return vm.macrosAreTooLarge ? NumericLimit.macroGrams.message : nil
    }

    private func maintenanceNote(_ maintenanceKcal: Int) -> some View {
        VStack(spacing: 2) {
            Text("Your body uses about \(Quantity.kcal(maintenanceKcal)) a day")
                .frame(height: Self.maintenanceLineHeight)
            Text(vm.maintenanceDelta.map(consequence) ?? "")
                .contentTransition(.opacity)
                .frame(height: Self.maintenanceLineHeight)
        }
        .font(AppFont.footnote)
        .foregroundStyle(AppColor.textSecondary)
        .lineLimit(1)
        .minimumScaleFactor(0.9)
    }

    private func consequence(of delta: Int) -> LocalizedStringKey {
        if delta == 0 { return "This target is the same, so your weight stays" }
        let difference = Quantity.kcal(abs(delta))
        return delta < 0
            ? "This target is \(difference) less, so you lose weight"
            : "This target is \(difference) more, so you gain weight"
    }

    private var macrosSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Macros")
                    .font(AppFont.title3)
                    .foregroundStyle(AppColor.textPrimary)
                Spacer()
                SegmentedControl(
                    [(.auto, String(localized: "Auto")), (.custom, String(localized: "Custom"))],
                    selection: modeBinding
                )
                .frame(width: 168)
            }
            macroCard
        }
    }

    private var macroCard: some View {
        CaloriesCardSurface(padding: 16) {
            VStack(spacing: 18) {
                stackedBar
                ForEach(Macro.allCases, id: \.self) { macro in
                    macroRow(macro)
                }
            }
        }
    }

    private var stackedBar: some View {
        GeometryReader { proxy in
            HStack(spacing: 0) {
                ForEach(Macro.allCases, id: \.self) { macro in
                    Rectangle()
                        .fill(macro.color)
                        .frame(width: proxy.size.width * (vm.share(of: macro) ?? 0))
                }
            }
            .animation(AppMotion.ease(duration: AppMotion.Duration.macroBarFill), value: Macro.allCases.map(vm.share))
        }
        .frame(height: 8)
        .background(AppColor.bgTint)
        .clipShape(Capsule(style: .continuous))
    }

    private func macroRow(_ macro: Macro) -> some View {
        HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 8) {
                    Circle().fill(macro.color).frame(width: 8, height: 8)
                    Text(macro.title)
                        .font(AppFont.bodyEmph)
                        .foregroundStyle(AppColor.textPrimary)
                }
                macroBreakdown(macro)
                    .padding(.leading, 16)
            }
            Spacer(minLength: 0)
            macroValue(macro)
        }
    }

    private func macroBreakdown(_ macro: Macro) -> some View {
        let breakdown = breakdown(of: macro)
        return Text(verbatim: breakdown)
            .font(AppFont.footnote)
            .monospacedDigit()
            .foregroundStyle(AppColor.textSecondary)
            .lineLimit(1)
            .contentTransition(.numericText(value: vm.kcal(of: macro) ?? 0))
            .animation(AppMotion.ease(duration: AppMotion.Duration.segmentedThumb), value: breakdown)
            .frame(height: 16)
    }

    private func breakdown(of macro: Macro) -> String {
        guard let kcal = vm.kcal(of: macro) else { return Self.noValue }
        guard let share = vm.share(of: macro) else { return Quantity.kcal(kcal) }
        return "\(share.formatted(.percent.precision(.fractionLength(0)))) · \(Quantity.kcal(kcal))"
    }

    private var macroValueWidth: CGFloat {
        ceil(56 * AppUIFont.macroField.pointSize / 15)
    }

    private var macroValueHeight: CGFloat {
        ceil(max(20, AppUIFont.macroField.lineHeight))
    }

    private func macroValue(_ macro: Macro) -> some View {
        let isCustom = vm.mode == .custom
        let grams = vm.grams(of: macro)
        let width = macroValueWidth + Self.macroInsets.left
        let height = macroValueHeight + Self.macroInsets.top + Self.macroInsets.bottom
        return HStack(spacing: 4) {
            ZStack(alignment: .trailing) {
                AnimatedNumber(
                    value: grams ?? 0,
                    animation: AppMotion.countTweenShort,
                    font: Font.system(size: 15, weight: .semibold, design: .rounded),
                    color: AppColor.textPrimary
                ) { grams == nil ? Self.noValue : Quantity.number($0) }
                    .opacity(isCustom ? 0 : 1)
                    .allowsHitTesting(false)
                NumericTextField(
                    text: Binding(get: { vm.text(of: macro) }, set: { vm.setText($0, of: macro) }),
                    isFocused: $focusedField.holds(.macro(macro)),
                    limit: .macroGrams,
                    font: AppUIFont.macroField,
                    textColor: UIColor(AppColor.textPrimary),
                    tintColor: UIColor(AppColor.accentSystem),
                    width: width,
                    alignment: .right,
                    placeholder: placeholder(of: macro),
                    placeholderColor: UIColor(AppColor.textSecondary),
                    contentInsets: Self.macroInsets,
                    onChange: { _ in },
                    onCommit: { vm.leave(macro) }
                )
                .opacity(isCustom ? 1 : 0)
                .allowsHitTesting(isCustom)
            }
            .frame(width: width, height: height, alignment: .trailing)
            Text("g")
                .font(AppFont.footnote)
                .foregroundStyle(AppColor.textSecondary)
        }
        .padding(.trailing, 12)
        .background(
            RoundedRectangle(cornerRadius: Radius.quickAddMacroInput, style: .continuous)
                .fill(AppColor.bgTint)
                .opacity(isCustom ? 1 : 0)
        )
    }

    private func placeholder(of macro: Macro) -> String {
        guard !vm.isTyped(macro), let grams = vm.grams(of: macro) else { return Self.noValue }
        return Quantity.number(grams)
    }

    private var modeBinding: Binding<DailyTargetEditorViewModel.Mode> {
        Binding(
            get: { vm.mode },
            set: { newMode in
                Keyboard.dismiss()
                withAnimation(AppMotion.ease(duration: AppMotion.Duration.segmentedThumb)) {
                    vm.switchMode(to: newMode)
                }
            }
        )
    }

    private func focusFieldToFix() {
        guard let field = vm.fieldToFix else { return }
        focusedField = field
    }

    private func handleUseCalculated() {
        Keyboard.dismiss()
        vm.useCalculated()
    }

    private func handleRecalculate() {
        Keyboard.dismiss()
        vm.recalculate()
    }

    private func handleCancel() {
        if vm.hasChanges {
            asksBeforeDiscard = true
            Keyboard.dismiss()
        } else {
            close()
        }
    }

    private func close() {
        Keyboard.dismiss()
        vm.floorClamped = false
        dismiss()
    }

    private func handleSave() {
        guard !vm.saving else { return }
        Keyboard.dismiss()
        vm.commitCalories()
        guard !vm.floorClamped else { return }
        Task {
            let saved = await vm.save(uid: uid)
            if saved {
                dismiss()
            }
        }
    }
}

private extension Macro {

    var title: String {
        switch self {
        case .protein: String(localized: "Protein")
        case .fat: String(localized: "Fat")
        case .carbs: String(localized: "Carbs")
        }
    }

    var color: Color {
        switch self {
        case .protein: AppColor.accentProtein
        case .fat: AppColor.accentFat
        case .carbs: AppColor.accentCarbs
        }
    }
}
