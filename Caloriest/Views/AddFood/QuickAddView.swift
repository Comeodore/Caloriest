import CaloriestShared
import OSLog
import SwiftUI
import UIKit

struct QuickAddView: View {

    private static let logger: Logger = .caloriest(.addFood)

    let meal: Meal
    let uid: String
    let day: CalendarDay
    @Binding var route: [AddSheetRoute]
    let onClose: () -> Void

    @State private var vm: QuickAddViewModel
    @State private var macrosExpanded = false
    @State private var kcalText = ""
    @Environment(\.dismiss) private var dismiss

    init(
        meal: Meal,
        uid: String,
        day: CalendarDay,
        route: Binding<[AddSheetRoute]>,
        onClose: @escaping () -> Void
    ) {
        self.meal = meal
        self.uid = uid
        self.day = day
        self._route = route
        self.onClose = onClose
        self._vm = State(initialValue: QuickAddViewModel(meal: meal, day: day))
    }

    var body: some View {
        VStack(spacing: 0) {
            AddFoodSheetHeader(
                title: "Quick add",
                leading: .back { handleBack() },
                doneTitle: "Save",
                doneIdentifier: AccessibilityID.AddFoodSheet.QuickAdd.saveButton,
                doneEnabled: vm.canSave,
                onDone: handleCommit
            )
            ScrollView {
                VStack(spacing: 0) {
                    calorieCard
                        .padding(.top, 8)
                    sectionEyebrow("Weight")
                    weightCard
                    macrosDisclosureHeader
                    if macrosExpanded {
                        macrosCard
                            .transition(.opacity)
                    }
                    sectionEyebrow("Name")
                    nameCard
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 24)
            }
            .scrollDismissesKeyboard(.interactively)
            .scrollIndicators(.hidden)
        }
        .background(tapOutsideDismissLayer)
        .toolbar(.hidden, for: .navigationBar)
        .onAppear {
            Self.logger.info("[AddFood] QuickAddView.appear meal=\(meal.rawValue, privacy: .public)")
        }
        .onDisappear {
            Self.logger.info("[AddFood] QuickAddView.disappear meal=\(meal.rawValue, privacy: .public)")
        }
    }

    private var calorieCard: some View {
        CaloriesCardSurface(padding: 20) {
            VStack(alignment: .leading, spacing: 0) {
                Text("\(meal.displayName.uppercased()) · CALORIES")
                    .font(AppFont.eyebrow)
                    .kerning(0.6)
                    .foregroundStyle(AppColor.textSecondary)
                HStack(spacing: 10) {
                    stepperButton(
                        decrement: true,
                        identifier: AccessibilityID.AddFoodSheet.QuickAdd.kcalDecrement
                    ) {
                        vm.adjustKcal(by: -10)
                    }
                    TextField("0", text: $kcalText)
                        .font(AppFont.quickAddKcal)
                        .kerning(-1.6)
                        .foregroundStyle(AppColor.textPrimary)
                        .multilineTextAlignment(.center)
                        .keyboardType(.numberPad)
                        .frame(maxWidth: .infinity)
                        .accessibilityLabel("Calories")
                        .accessibilityIdentifier(AccessibilityID.AddFoodSheet.QuickAdd.kcalField)
                        .onChange(of: kcalText) { _, newValue in
                            let sanitized = Self.sanitize(newValue, maxDigits: Self.maxKcalDigits)
                            if sanitized != newValue { kcalText = sanitized }
                            vm.setKcal(Int(sanitized) ?? 0)
                        }
                        .onChange(of: vm.kcal) { _, newValue in
                            let text = newValue == 0 ? "" : String(newValue)
                            if kcalText != text { kcalText = text }
                        }
                    stepperButton(
                        decrement: false,
                        identifier: AccessibilityID.AddFoodSheet.QuickAdd.kcalIncrement
                    ) {
                        vm.adjustKcal(by: 10)
                    }
                }
                .padding(.top, 8)
                Text("kcal")
                    .font(AppFont.caption1)
                    .kerning(0.4)
                    .foregroundStyle(AppColor.textTertiary)
                    .frame(maxWidth: .infinity)
                    .padding(.top, 4)
            }
        }
    }

    private var macrosCard: some View {
        CaloriesCardSurface(padding: 0) {
            VStack(spacing: 0) {
                QuickAddMacroField(
                    tint: AppColor.accentProtein,
                    label: "Protein",
                    value: Binding(get: { vm.proteinG }, set: { vm.setProtein($0) }),
                    identifier: AccessibilityID.AddFoodSheet.QuickAdd.proteinField,
                    showsSeparator: false
                )
                QuickAddMacroField(
                    tint: AppColor.accentFat,
                    label: "Fat",
                    value: Binding(get: { vm.fatG }, set: { vm.setFat($0) }),
                    identifier: AccessibilityID.AddFoodSheet.QuickAdd.fatField,
                    showsSeparator: true
                )
                QuickAddMacroField(
                    tint: AppColor.accentCarbs,
                    label: "Carbs",
                    value: Binding(get: { vm.carbsG }, set: { vm.setCarbs($0) }),
                    identifier: AccessibilityID.AddFoodSheet.QuickAdd.carbsField,
                    showsSeparator: true
                )
            }
        }
    }

    private var weightCard: some View {
        CaloriesCardSurface(padding: 0) {
            QuickAddWeightField(grams: vm.grams) { vm.setGrams($0) }
        }
    }

    private var nameCard: some View {
        CaloriesCardSurface(padding: 0) {
            HStack(spacing: 8) {
                PencilIcon(size: 17, color: AppColor.textSecondary)
                QuickAddNameField(text: $vm.name, placeholder: "Required — e.g. Trail mix")
                    .frame(maxWidth: .infinity)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
        }
    }

    private var tapOutsideDismissLayer: some View {
        SheetBackground()
            .ignoresSafeArea()
            .contentShape(Rectangle())
            .onTapGesture {
                dismissKeyboard()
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

    private var macrosDisclosureHeader: some View {
        Button {
            withAnimation(AppMotion.ease(duration: AppMotion.Duration.disclosureGrid)) {
                macrosExpanded.toggle()
            }
        } label: {
            HStack(spacing: 6) {
                Text("Macros · optional")
                    .font(AppFont.eyebrow)
                    .kerning(0.6)
                    .foregroundStyle(AppColor.textSecondary)
                Spacer(minLength: 0)
                ChevronDownIcon(size: 14, color: AppColor.textSecondary)
                    .rotationEffect(.degrees(macrosExpanded ? 0 : -90))
                    .animation(AppMotion.ease(duration: AppMotion.Duration.chevronRotate), value: macrosExpanded)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 4)
            .padding(.top, 16)
            .padding(.bottom, 8)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Macros, optional")
        .accessibilityHint(macrosExpanded ? "Collapse" : "Expand")
        .accessibilityIdentifier(AccessibilityID.AddFoodSheet.QuickAdd.macrosDisclosure)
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
        .accessibilityLabel(decrement ? "Decrease calories by 10" : "Increase calories by 10")
        .accessibilityIdentifier(identifier)
    }

    private static let maxKcalDigits = 4

    private static func sanitize(_ raw: String, maxDigits: Int) -> String {
        String(raw.digitsOnly.prefix(maxDigits))
    }

    private func handleBack() {
        Self.logger.info("[AddFood] QuickAddView.back meal=\(meal.rawValue, privacy: .public)")
        dismissKeyboard()
        if route.isEmpty {
            dismiss()
        } else {
            route.removeLast()
        }
    }

    private func handleCommit() {
        guard vm.canSave else { return }
        dismissKeyboard()
        Self.logger.info("[AddFood] QuickAddView.commit tap meal=\(meal.rawValue, privacy: .public)")
        Task {
            let didCommit = await vm.commit(uid: uid)
            if didCommit {
                onClose()
            }
        }
    }
}

private struct QuickAddMacroField: View {

    private static let precision = 2
    private static let maxIntDigits = 3
    private static let maximum: Double = 999.99

    let tint: Color
    let label: String
    @Binding var value: Double
    let identifier: String
    let showsSeparator: Bool

    @State private var draft: String = ""
    @FocusState private var focused: Bool

    var body: some View {
        HStack(spacing: 12) {
            Circle()
                .fill(tint)
                .frame(width: 8, height: 8)
            Text(label)
                .font(AppFont.subhead)
                .kerning(-0.24)
                .foregroundStyle(AppColor.textPrimary)
                .frame(maxWidth: .infinity, alignment: .leading)
            TextField("0", text: $draft)
                .font(.system(size: 15, weight: .semibold, design: .rounded).monospacedDigit())
                .foregroundStyle(AppColor.textPrimary)
                .multilineTextAlignment(.trailing)
                .keyboardType(.decimalPad)
                .focused($focused)
                .frame(width: 64)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(AppColor.bgTint)
                )
                .accessibilityLabel(label)
                .accessibilityIdentifier(identifier)
                .onChange(of: draft) { _, _ in evaluateLive() }
                .onChange(of: focused) { _, isFocused in
                    if !isFocused { commit() }
                }
                .onSubmit { commit() }
            Text("g")
                .font(AppFont.footnote)
                .foregroundStyle(AppColor.textSecondary)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .overlay(alignment: .top) {
            if showsSeparator {
                HairlineSeparator()
            }
        }
        .onAppear {
            draft = value > 0 ? format(value) : ""
        }
        .onChange(of: value) { _, newValue in
            if !focused {
                draft = newValue > 0 ? format(newValue) : ""
            }
        }
    }

    private func sanitize(_ raw: String) -> String {
        let normalized = raw.replacingOccurrences(of: ",", with: ".")
        let allowed = normalized.filter { $0.isNumber || $0 == "." }
        if let dotIndex = allowed.firstIndex(of: ".") {
            let head = String(allowed[..<dotIndex])
                .digitsOnly
                .prefix(Self.maxIntDigits)
            let tail = String(allowed[allowed.index(after: dotIndex)...])
                .digitsOnly
                .prefix(Self.precision)
            return String(head) + "." + String(tail)
        }
        return String(allowed.digitsOnly.prefix(Self.maxIntDigits))
    }

    private func evaluateLive() {
        let sanitized = sanitize(draft)
        if sanitized != draft {
            draft = sanitized
            return
        }
        if sanitized.isEmpty {
            value = 0
            return
        }
        guard let parsed = Double(sanitized) else {
            value = 0
            return
        }
        value = min(parsed, Self.maximum)
    }

    private func commit() {
        if draft.isEmpty {
            value = 0
            return
        }
        let parsed = min(Double(draft) ?? 0, Self.maximum)
        let factor = pow(10.0, Double(Self.precision))
        let rounded = (parsed * factor).rounded() / factor
        value = rounded
        draft = rounded > 0 ? format(rounded) : ""
    }

    private func format(_ n: Double) -> String {
        if n == n.rounded() {
            return String(Int(n))
        }
        return String(format: "%.\(Self.precision)f", n)
    }
}

private struct QuickAddWeightField: View {

    private static let logger: Logger = .caloriest(.addFood)
    private static let minimum = QuickAddViewModel.minServingG
    private static let maximum = QuickAddViewModel.maxServingG
    private static let defaultGrams = QuickAddViewModel.defaultServingG
    private static let invalidPulseDuration: Double = 0.55

    let grams: Int
    let onChange: (Int) -> Void

    @State private var draft: String = ""
    @State private var isInvalid: Bool = false
    @State private var invalidPulseCount: Int = 0
    @State private var pulseTask: Task<Void, Never>?
    @FocusState private var focused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 12) {
                Text("Weight")
                    .font(AppFont.subhead)
                    .kerning(-0.24)
                    .foregroundStyle(AppColor.textPrimary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                TextField("100", text: $draft)
                    .font(.system(size: 15, weight: .semibold, design: .rounded).monospacedDigit())
                    .foregroundStyle(AppColor.textPrimary)
                    .multilineTextAlignment(.trailing)
                    .keyboardType(.numberPad)
                    .focused($focused)
                    .frame(width: 64)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(backgroundFill)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .strokeBorder(borderColor, lineWidth: 1)
                    )
                    .animation(AppMotion.ease(duration: 0.32), value: isInvalid)
                    .accessibilityLabel("Weight")
                    .accessibilityIdentifier(AccessibilityID.AddFoodSheet.QuickAdd.weightField)
                    .onChange(of: draft) { _, _ in evaluateLive() }
                    .onChange(of: focused) { _, isFocused in
                        if !isFocused { commit() }
                    }
                    .onSubmit { commit() }
                Text("g")
                    .font(AppFont.footnote)
                    .foregroundStyle(AppColor.textSecondary)
            }
            Text("Enter \(Self.minimum)\u{2013}\(Self.maximum) g")
                .font(.system(size: 11.5, weight: .regular))
                .tracking(-0.05)
                .foregroundStyle(isInvalid ? AppColor.destructive : AppColor.textTertiary)
                .animation(AppMotion.ease(duration: 0.22), value: isInvalid)
                .lineLimit(1)
                .accessibilityIdentifier(AccessibilityID.AddFoodSheet.QuickAdd.weightHint)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .sensoryFeedback(.warning, trigger: invalidPulseCount)
        .onAppear {
            draft = String(grams)
        }
        .onDisappear {
            pulseTask?.cancel()
            pulseTask = nil
        }
        .onChange(of: grams) { _, newValue in
            if !focused {
                draft = String(newValue)
            }
        }
    }

    private var backgroundFill: Color {
        if isInvalid { return AppColor.destructive.opacity(0.14) }
        return AppColor.bgTint
    }

    private var borderColor: Color {
        isInvalid ? AppColor.destructive.opacity(0.55) : .clear
    }

    private var maxIntDigits: Int {
        max(1, String(Self.maximum).count)
    }

    private func sanitize(_ raw: String) -> String {
        String(raw.digitsOnly.prefix(maxIntDigits))
    }

    private func evaluateLive() {
        let sanitized = sanitize(draft)
        if sanitized != draft {
            draft = sanitized
            return
        }
        if sanitized.isEmpty {
            if isInvalid { isInvalid = false }
            onChange(Self.defaultGrams)
            return
        }
        guard let parsed = Int(sanitized) else {
            if isInvalid { isInvalid = false }
            onChange(Self.defaultGrams)
            return
        }
        if parsed >= Self.minimum, parsed <= Self.maximum {
            onChange(parsed)
            if isInvalid { isInvalid = false }
        } else {
            if !isInvalid { isInvalid = true }
        }
    }

    private func commit() {
        if draft.isEmpty {
            if isInvalid { isInvalid = false }
            onChange(Self.defaultGrams)
            return
        }
        if let parsed = Int(draft), parsed >= Self.minimum, parsed <= Self.maximum {
            onChange(parsed)
            draft = String(parsed)
            if isInvalid { isInvalid = false }
            return
        }
        Self.logger.info(
            "[AddFood] QuickAddWeightField.invalid typed=\(draft, privacy: .public)"
        )
        invalidPulseCount &+= 1
        pulseTask?.cancel()
        pulseTask = Task { @MainActor in
            try? await Task.sleep(for: .seconds(Self.invalidPulseDuration))
            if Task.isCancelled { return }
            if !focused {
                draft = ""
            }
        }
    }
}
