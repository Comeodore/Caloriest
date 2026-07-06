import CaloriestShared
import OSLog
import SwiftUI

struct DailyTargetEditorView: View {

    private static let logger: Logger = .caloriest(.profile)

    let uid: String

    @State private var vm: DailyTargetEditorViewModel
    @State private var kcalText: String
    @State private var proteinText: String
    @State private var fatText: String
    @State private var carbsText: String
    @State private var floorClampCount: Int = 0
    @State private var editingKcal: Bool = false
    @Environment(\.dismiss) private var dismiss

    init(uid: String, viewModel: DailyTargetEditorViewModel) {
        self.uid = uid
        self._vm = State(initialValue: viewModel)
        self._kcalText = State(initialValue: String(viewModel.targetKcal))
        self._proteinText = State(initialValue: MacroFormat.oneDecimal(viewModel.protein))
        self._fatText = State(initialValue: MacroFormat.oneDecimal(viewModel.fat))
        self._carbsText = State(initialValue: MacroFormat.oneDecimal(viewModel.carbs))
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
            }
            .scrollIndicators(.hidden)
            .scrollDismissesKeyboard(.interactively)
            .background(tapDismissLayer)
            .navigationTitle("Daily target")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { toolbarContent }
        }
        .sensoryFeedback(.warning, trigger: floorClampCount)
        .onChange(of: vm.targetKcal) { _, newValue in
            let desired = String(newValue)
            if kcalText != desired {
                kcalText = desired
            }
        }
        .onChange(of: vm.floorClamped) { _, clamped in
            if clamped {
                floorClampCount += 1
                vm.floorClamped = false
            }
        }
        .onChange(of: vm.mode) { _, _ in syncMacroTextFromModel() }
        .onAppear {
            Self.logger.info("[Profile] dailyTargetEditor.appear uid=\(uid, privacy: .private)")
        }
        .onDisappear {
            Self.logger.info("[Profile] dailyTargetEditor.disappear")
        }
    }

    @ToolbarContentBuilder
    private var toolbarContent: some ToolbarContent {
        ToolbarItem(placement: .cancellationAction) {
            Button("Cancel") { handleCancel() }
                .accessibilityIdentifier(AccessibilityID.Profile.dailyTargetCancel)
        }
        ToolbarItem(placement: .confirmationAction) {
            Button("Save") { handleSave() }
                .fontWeight(.semibold)
                .disabled(vm.saving)
                .accessibilityIdentifier(AccessibilityID.Profile.dailyTargetSave)
        }
    }

    private static let calorieHeaderHeight: CGFloat = 28

    private var calorieCard: some View {
        CaloriesCardSurface(padding: 20) {
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .center) {
                    Text("DAILY CALORIE TARGET")
                        .font(AppFont.eyebrow)
                        .kerning(0.6)
                        .foregroundStyle(AppColor.textSecondary)
                    Spacer()
                    calorieChip
                }
                .frame(height: Self.calorieHeaderHeight)
                kcalRow
                    .padding(.top, 10)
                if vm.maintenanceKcal != nil {
                    maintenanceBar
                        .padding(.top, 16)
                }
            }
        }
    }

    private var calorieChip: some View {
        Button { handleFromMacros() } label: {
            HStack(spacing: 4) {
                Image(systemName: "sparkles")
                    .font(.system(size: 10, weight: .semibold))
                Text("From macros")
                    .font(.system(size: 11, weight: .semibold, design: .default))
            }
            .foregroundStyle(AppColor.accentSystem)
            .padding(.horizontal, 9)
            .padding(.vertical, 4)
            .background(Capsule().fill(AppColor.bgTint))
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .opacity(vm.mode == .custom ? 1 : 0)
        .scaleEffect(vm.mode == .custom ? 1 : 0.92)
        .allowsHitTesting(vm.mode == .custom)
        .accessibilityIdentifier(AccessibilityID.Profile.dailyTargetFromMacros)
    }

    private var kcalFont: UIFont {
        AppUIFont.rounded(size: 52, weight: .bold)
    }

    private var kcalFieldWidth: CGFloat {
        let measureText = kcalText.isEmpty ? "0" : kcalText
        let measured = (measureText as NSString)
            .size(withAttributes: [.font: kcalFont, .kern: -1.4])
            .width
        return ceil(measured) + 8
    }

    private var kcalLineHeight: CGFloat {
        ceil(kcalFont.lineHeight)
    }

    private var kcalRow: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            VStack(alignment: .leading, spacing: 4) {
                ZStack(alignment: .leading) {
                    AnimatedNumber(
                        value: Double(vm.targetKcal),
                        animation: AppMotion.countTween,
                        font: Font(kcalFont),
                        color: AppColor.textPrimary,
                        kerning: -1.4
                    ) { "\(Int($0.rounded()))" }
                        .frame(width: kcalFieldWidth, height: kcalLineHeight, alignment: .leading)
                        .opacity(editingKcal ? 0 : 1)
                        .allowsHitTesting(false)
                    NumericTextField(
                        text: $kcalText,
                        isFocused: $editingKcal,
                        maxIntDigits: 4,
                        precision: 0,
                        font: kcalFont,
                        textColor: UIColor(AppColor.textPrimary),
                        tintColor: UIColor(AppColor.accentSystem),
                        width: kcalFieldWidth,
                        alignment: .left,
                        placeholder: "0",
                        kerning: -1.4,
                        accessibilityIdentifier: AccessibilityID.Profile.dailyTargetKcalField,
                        accessibilityLabel: "Daily calorie target",
                        onChange: { vm.setTargetKcal(Int($0) ?? 0) },
                        onCommit: { vm.commitFloor() }
                    )
                    .frame(width: kcalFieldWidth, height: kcalLineHeight, alignment: .leading)
                    .opacity(editingKcal ? 1 : 0)
                    .allowsHitTesting(editingKcal)
                }
                .frame(width: kcalFieldWidth, height: kcalLineHeight, alignment: .leading)
                .contentShape(Rectangle())
                .onTapGesture { editingKcal = true }
                .unredacted()
                RoundedRectangle(cornerRadius: 1, style: .continuous)
                    .fill(AppColor.accentSystem.opacity(0.35))
                    .frame(width: kcalFieldWidth, height: 2)
            }
            Text("kcal")
                .font(AppFont.unitLabel)
                .foregroundStyle(AppColor.textSecondary)
            Spacer()
        }
    }

    private var maintenanceBar: some View {
        VStack(alignment: .leading, spacing: 8) {
            GeometryReader { proxy in
                ZStack(alignment: .leading) {
                    Capsule().fill(AppColor.bgTint)
                    Capsule()
                        .fill(AppColor.accentCalories)
                        .frame(width: proxy.size.width * min((vm.maintenanceProgress ?? 0) / 1.25, 1))
                        .animation(
                            AppMotion.ease(duration: AppMotion.Duration.macroBarFill),
                            value: vm.maintenanceProgress
                        )
                }
            }
            .frame(height: 4)
            Text(maintenanceCaption)
                .font(AppFont.footnote)
                .foregroundStyle(AppColor.textSecondary)
        }
    }

    private var maintenanceCaption: String {
        guard let maintenance = vm.maintenanceKcal, let delta = vm.maintenanceDelta else { return "" }
        let maintenanceText = maintenance.formatted(.number.grouping(.automatic))
        if delta == 0 {
            return "At maintenance \(maintenanceText)"
        }
        let sign = delta > 0 ? "+" : "−"
        return "\(sign)\(abs(delta)) vs maintenance \(maintenanceText)"
    }

    private var macrosSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Macros")
                    .font(AppFont.title3)
                    .foregroundStyle(AppColor.textPrimary)
                Spacer()
                DailyTargetSegmented(mode: modeBinding)
                    .frame(width: 168)
            }
            macroCard
        }
    }

    private var macroSpecs: [MacroSpec] {
        [
            MacroSpec(
                label: "Protein",
                color: AppColor.accentProtein,
                percent: vm.proteinPercent,
                kcal: vm.proteinKcal,
                grams: vm.protein,
                text: $proteinText,
                identifier: AccessibilityID.Profile.dailyTargetProteinField
            ) { vm.setProtein($0) },
            MacroSpec(
                label: "Fat",
                color: AppColor.accentFat,
                percent: vm.fatPercent,
                kcal: vm.fatKcal,
                grams: vm.fat,
                text: $fatText,
                identifier: AccessibilityID.Profile.dailyTargetFatField
            ) { vm.setFat($0) },
            MacroSpec(
                label: "Carbs",
                color: AppColor.accentCarbs,
                percent: vm.carbsPercent,
                kcal: vm.carbsKcal,
                grams: vm.carbs,
                text: $carbsText,
                identifier: AccessibilityID.Profile.dailyTargetCarbsField
            ) { vm.setCarbs($0) }
        ]
    }

    private var macroCard: some View {
        CaloriesCardSurface(padding: 16) {
            VStack(spacing: 14) {
                stackedBar
                ForEach(macroSpecs) { spec in
                    macroRow(spec)
                }
            }
        }
    }

    private var stackedBar: some View {
        GeometryReader { proxy in
            let width = proxy.size.width
            HStack(spacing: 0) {
                Rectangle()
                    .fill(AppColor.accentProtein)
                    .frame(width: width * vm.proteinShare)
                Rectangle()
                    .fill(AppColor.accentFat)
                    .frame(width: width * vm.fatShare)
                Rectangle()
                    .fill(AppColor.accentCarbs)
                    .frame(width: width * vm.carbsShare)
            }
            .clipShape(Capsule(style: .continuous))
            .animation(AppMotion.ease(duration: AppMotion.Duration.macroBarFill), value: vm.proteinShare)
            .animation(AppMotion.ease(duration: AppMotion.Duration.macroBarFill), value: vm.fatShare)
        }
        .frame(height: 8)
    }

    private func macroRow(_ spec: MacroSpec) -> some View {
        HStack(spacing: 10) {
            HStack(spacing: 8) {
                Circle().fill(spec.color).frame(width: 8, height: 8)
                Text(spec.label)
                    .font(AppFont.bodyEmph)
                    .foregroundStyle(AppColor.textPrimary)
            }
            .frame(width: 92, alignment: .leading)
            macroBreakdown(spec)
                .frame(maxWidth: .infinity, alignment: .leading)
            macroValue(spec)
        }
    }

    private static let breakdownRowHeight: CGFloat = 18
    private static let breakdownPercentWidth: CGFloat = 36
    private static let breakdownKcalWidth: CGFloat = 64

    private func macroBreakdown(_ spec: MacroSpec) -> some View {
        HStack(spacing: 8) {
            AnimatedNumber(
                value: Double(spec.percent),
                animation: AppMotion.countTweenShort,
                font: AppFont.footnote,
                color: AppColor.textSecondary
            ) { "\(Int($0.rounded()))%" }
                .frame(width: Self.breakdownPercentWidth, height: Self.breakdownRowHeight, alignment: .leading)
            Text("·")
                .font(AppFont.footnote)
                .foregroundStyle(AppColor.textTertiary)
                .frame(height: Self.breakdownRowHeight)
            AnimatedNumber(
                value: Double(spec.kcal),
                animation: AppMotion.countTweenShort,
                font: AppFont.footnote,
                color: AppColor.textSecondary
            ) { "\(Int($0.rounded())) kcal" }
                .frame(width: Self.breakdownKcalWidth, height: Self.breakdownRowHeight, alignment: .leading)
        }
        .frame(height: Self.breakdownRowHeight)
    }

    private static let macroValueWidth: CGFloat = 56
    private static let macroValueHeight: CGFloat = 20

    private func macroValue(_ spec: MacroSpec) -> some View {
        let isCustom = vm.mode == .custom
        return HStack(spacing: 4) {
            ZStack(alignment: .trailing) {
                AnimatedNumber(
                    value: spec.grams,
                    animation: AppMotion.countTweenShort,
                    font: .system(size: 15, weight: .semibold, design: .rounded),
                    color: AppColor.textPrimary
                ) { MacroFormat.oneDecimal($0) }
                    .frame(width: Self.macroValueWidth, height: Self.macroValueHeight, alignment: .trailing)
                    .opacity(isCustom ? 0 : 1)
                    .allowsHitTesting(false)
                NumericTextField(
                    text: spec.text,
                    maxIntDigits: 3,
                    precision: 1,
                    font: AppUIFont.macroField,
                    textColor: UIColor(AppColor.textPrimary),
                    tintColor: UIColor(AppColor.accentSystem),
                    width: Self.macroValueWidth,
                    alignment: .right,
                    placeholder: "0",
                    accessibilityIdentifier: spec.identifier
                ) { spec.onChange(Double($0) ?? 0) }
                    .frame(width: Self.macroValueWidth, height: Self.macroValueHeight, alignment: .trailing)
                    .opacity(isCustom ? 1 : 0)
                    .allowsHitTesting(isCustom)
            }
            .frame(width: Self.macroValueWidth, height: Self.macroValueHeight)
            Text("g")
                .font(AppFont.footnote)
                .foregroundStyle(AppColor.textSecondary)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(
            RoundedRectangle(cornerRadius: Radius.quickAddMacroInput, style: .continuous)
                .fill(AppColor.bgTint)
                .opacity(isCustom ? 1 : 0)
        )
    }

    private var modeBinding: Binding<DailyTargetEditorViewModel.Mode> {
        Binding(
            get: { vm.mode },
            set: { newMode in
                dismissKeyboard()
                withAnimation(AppMotion.ease(duration: AppMotion.Duration.segmentedThumb)) {
                    vm.switchMode(to: newMode)
                }
            }
        )
    }

    private var tapDismissLayer: some View {
        SheetBackground()
            .ignoresSafeArea()
            .contentShape(Rectangle())
            .onTapGesture { dismissKeyboard() }
    }

    private func syncMacroTextFromModel() {
        proteinText = MacroFormat.oneDecimal(vm.protein)
        fatText = MacroFormat.oneDecimal(vm.fat)
        carbsText = MacroFormat.oneDecimal(vm.carbs)
    }

    private func handleFromMacros() {
        dismissKeyboard()
        vm.applyFromMacros()
    }

    private func handleCancel() {
        Self.logger.info("[Profile] dailyTargetEditor.cancel uid=\(uid, privacy: .private)")
        dismissKeyboard()
        dismiss()
    }

    private func handleSave() {
        guard !vm.saving else { return }
        dismissKeyboard()
        Self.logger.info("[Profile] dailyTargetEditor.save tap uid=\(uid, privacy: .private)")
        Task {
            let saved = await vm.save(uid: uid)
            if saved {
                dismiss()
            }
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
}

extension DailyTargetEditorView {

    private struct MacroSpec: Identifiable {
        let label: String
        let color: Color
        let percent: Int
        let kcal: Int
        let grams: Double
        let text: Binding<String>
        let identifier: String
        let onChange: (Double) -> Void

        var id: String {
            label
        }
    }
}
