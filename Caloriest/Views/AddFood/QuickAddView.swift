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
    @State private var gramsText = ""
    @State private var proteinText = ""
    @State private var fatText = ""
    @State private var carbsText = ""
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
                macroRow(
                    tint: AppColor.accentProtein,
                    label: "Protein",
                    text: $proteinText,
                    commit: vm.setProtein,
                    identifier: AccessibilityID.AddFoodSheet.QuickAdd.proteinField,
                    showsSeparator: false
                )
                macroRow(
                    tint: AppColor.accentFat,
                    label: "Fat",
                    text: $fatText,
                    commit: vm.setFat,
                    identifier: AccessibilityID.AddFoodSheet.QuickAdd.fatField,
                    showsSeparator: true
                )
                macroRow(
                    tint: AppColor.accentCarbs,
                    label: "Carbs",
                    text: $carbsText,
                    commit: vm.setCarbs,
                    identifier: AccessibilityID.AddFoodSheet.QuickAdd.carbsField,
                    showsSeparator: true
                )
            }
        }
    }

    private var weightCard: some View {
        CaloriesCardSurface(padding: 0) {
            HStack(spacing: 12) {
                Text("Weight")
                    .font(AppFont.subhead)
                    .kerning(-0.24)
                    .foregroundStyle(AppColor.textPrimary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                TextField("100", text: $gramsText)
                    .font(.system(size: 15, weight: .semibold, design: .rounded).monospacedDigit())
                    .foregroundStyle(AppColor.textPrimary)
                    .multilineTextAlignment(.trailing)
                    .keyboardType(.numberPad)
                    .frame(width: 64)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(AppColor.bgTint)
                    )
                    .accessibilityLabel("Weight")
                    .accessibilityIdentifier(AccessibilityID.AddFoodSheet.QuickAdd.weightField)
                    .onChange(of: gramsText) { _, newValue in
                        var sanitized = Self.sanitize(newValue, maxDigits: Self.maxWeightDigits)
                        if let typed = Int(sanitized), typed > QuickAddViewModel.maxServingG {
                            sanitized = String(QuickAddViewModel.maxServingG)
                        }
                        if sanitized != newValue { gramsText = sanitized }
                        vm.setGrams(Int(sanitized) ?? QuickAddViewModel.defaultServingG)
                    }
                Text("g")
                    .font(AppFont.footnote)
                    .foregroundStyle(AppColor.textSecondary)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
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

    private func macroRow(
        tint: Color,
        label: String,
        text: Binding<String>,
        commit: @escaping (Int) -> Void,
        identifier: String,
        showsSeparator: Bool
    ) -> some View {
        HStack(spacing: 12) {
            Circle()
                .fill(tint)
                .frame(width: 8, height: 8)
            Text(label)
                .font(AppFont.subhead)
                .kerning(-0.24)
                .foregroundStyle(AppColor.textPrimary)
                .frame(maxWidth: .infinity, alignment: .leading)
            TextField("0", text: text)
                .font(.system(size: 15, weight: .semibold, design: .rounded).monospacedDigit())
                .foregroundStyle(AppColor.textPrimary)
                .multilineTextAlignment(.trailing)
                .keyboardType(.numberPad)
                .frame(width: 64)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(AppColor.bgTint)
                )
                .accessibilityLabel(label)
                .accessibilityIdentifier(identifier)
                .onChange(of: text.wrappedValue) { _, newValue in
                    let sanitized = Self.sanitize(newValue, maxDigits: Self.maxMacroDigits)
                    if sanitized != newValue { text.wrappedValue = sanitized }
                    commit(Int(sanitized) ?? 0)
                }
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
    }

    private static let maxKcalDigits = 4
    private static let maxMacroDigits = 3
    private static let maxWeightDigits = 4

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
