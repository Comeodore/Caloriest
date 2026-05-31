import CaloriestShared
import OSLog
import SwiftUI
import UIKit

struct QuickAddView: View {

    enum Field: Hashable, CaseIterable {
        case kcal, protein, fat, carbs, name
    }

    private static let logger: Logger = .caloriest(.addFood)
    private static let nameMaxLength = 40

    let meal: Meal
    let uid: String
    @Binding var route: [AddSheetRoute]
    let onClose: () -> Void

    @State private var vm: QuickAddViewModel
    @State private var focusedField: Field?
    @Environment(\.dismiss) private var dismiss

    init(meal: Meal, uid: String, route: Binding<[AddSheetRoute]>, onClose: @escaping () -> Void) {
        self.meal = meal
        self.uid = uid
        self._route = route
        self.onClose = onClose
        self._vm = State(initialValue: QuickAddViewModel(meal: meal))
    }

    var body: some View {
        VStack(spacing: 0) {
            AddFoodSheetHeader(
                title: "Quick Add",
                leading: .back { handleBack() },
                doneTitle: "Add",
                doneIdentifier: AccessibilityID.AddFoodSheet.QuickAdd.saveButton,
                doneEnabled: vm.canSave,
                onDone: handleCommit
            )
            ScrollView {
                VStack(spacing: 0) {
                    calorieCard
                        .padding(.top, 8)
                    sectionEyebrow("Macros · optional")
                    macrosCard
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
                    CaloriestTextField(
                        text: kcalBinding,
                        field: .kcal,
                        focusedField: $focusedField,
                        placeholder: "0",
                        font: .systemFont(ofSize: 56, weight: .bold).rounded().monospacedDigits(),
                        textColor: AppUIColor.textPrimary,
                        tintColor: AppUIColor.accentSystem,
                        textAlignment: .center,
                        keyboardType: .numberPad,
                        kerning: -1.6,
                        maxLength: nil,
                        accessibilityIdentifier: AccessibilityID.AddFoodSheet.QuickAdd.kcalField,
                        accessibilityLabel: "Calories",
                        toolbar: toolbarSpec(for: .kcal)
                    )
                    .frame(maxWidth: .infinity)
                    .frame(height: 60)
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
                    binding: macroBinding(\.proteinG, set: vm.setProtein),
                    identifier: AccessibilityID.AddFoodSheet.QuickAdd.proteinField,
                    field: .protein,
                    showsSeparator: false
                )
                macroRow(
                    tint: AppColor.accentFat,
                    label: "Fat",
                    binding: macroBinding(\.fatG, set: vm.setFat),
                    identifier: AccessibilityID.AddFoodSheet.QuickAdd.fatField,
                    field: .fat,
                    showsSeparator: true
                )
                macroRow(
                    tint: AppColor.accentCarbs,
                    label: "Carbs",
                    binding: macroBinding(\.carbsG, set: vm.setCarbs),
                    identifier: AccessibilityID.AddFoodSheet.QuickAdd.carbsField,
                    field: .carbs,
                    showsSeparator: true
                )
            }
        }
    }

    private var nameCard: some View {
        CaloriesCardSurface(padding: 0) {
            HStack(spacing: 8) {
                PencilIcon(size: 17, color: AppColor.textSecondary)
                CaloriestTextField(
                    text: $vm.name,
                    field: .name,
                    focusedField: $focusedField,
                    placeholder: "Required — e.g. Trail mix",
                    font: .systemFont(ofSize: 17, weight: .regular),
                    textColor: AppUIColor.textPrimary,
                    tintColor: AppUIColor.accentSystem,
                    textAlignment: .natural,
                    keyboardType: .default,
                    kerning: -0.43,
                    maxLength: Self.nameMaxLength,
                    accessibilityIdentifier: AccessibilityID.AddFoodSheet.QuickAdd.nameField,
                    accessibilityLabel: "Name",
                    toolbar: toolbarSpec(for: .name)
                )
                .frame(height: 24)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
        }
    }

    private var tapOutsideDismissLayer: some View {
        AppColor.bgBase
            .contentShape(Rectangle())
            .onTapGesture {
                if focusedField != nil {
                    focusedField = nil
                }
            }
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
        binding: Binding<String>,
        identifier: String,
        field: Field,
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
            CaloriestTextField(
                text: binding,
                field: field,
                focusedField: $focusedField,
                placeholder: "0",
                font: .systemFont(ofSize: 15, weight: .semibold).rounded().monospacedDigits(),
                textColor: AppUIColor.textPrimary,
                tintColor: AppUIColor.accentSystem,
                textAlignment: .right,
                keyboardType: .numberPad,
                kerning: nil,
                maxLength: nil,
                accessibilityIdentifier: identifier,
                accessibilityLabel: label,
                toolbar: toolbarSpec(for: field)
            )
            .frame(width: 64, height: 22)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(AppColor.bgTint)
            )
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

    private var kcalBinding: Binding<String> {
        Binding(
            get: { vm.kcal == 0 ? "" : String(vm.kcal) },
            set: { vm.setKcal(Self.parseInt($0)) }
        )
    }

    private func macroBinding(
        _ keyPath: KeyPath<QuickAddViewModel, Int>,
        set: @escaping (Int) -> Void
    ) -> Binding<String> {
        Binding(
            get: {
                let value = vm[keyPath: keyPath]
                return value == 0 ? "" : String(value)
            },
            set: { set(Self.parseInt($0)) }
        )
    }

    private func toolbarSpec(for field: Field) -> CaloriestTextField<Field>.ToolbarSpec {
        let order = Field.allCases
        let index = order.firstIndex(of: field) ?? 0
        return CaloriestTextField.ToolbarSpec(
            doneIdentifier: AccessibilityID.AddFoodSheet.QuickAdd.keyboardDoneButton,
            previousIdentifier: AccessibilityID.AddFoodSheet.QuickAdd.keyboardPreviousButton,
            nextIdentifier: AccessibilityID.AddFoodSheet.QuickAdd.keyboardNextButton,
            onDone: handleKeyboardDone,
            onPrevious: { moveFocus(to: index - 1) },
            onNext: { moveFocus(to: index + 1) },
            previousEnabled: index > 0,
            nextEnabled: index < order.count - 1
        )
    }

    private func moveFocus(to index: Int) {
        let order = Field.allCases
        guard order.indices.contains(index) else { return }
        Self.logger.info("[AddFood] QuickAddView.moveFocus index=\(index, privacy: .public)")
        focusedField = order[index]
    }

    private func handleKeyboardDone() {
        Self.logger.info("[AddFood] QuickAddView.keyboardDone meal=\(meal.rawValue, privacy: .public)")
        focusedField = nil
    }

    private static func parseInt(_ raw: String) -> Int {
        Int(raw.digitsOnly) ?? 0
    }

    private func handleBack() {
        Self.logger.info("[AddFood] QuickAddView.back meal=\(meal.rawValue, privacy: .public)")
        focusedField = nil
        if route.isEmpty {
            dismiss()
        } else {
            route.removeLast()
        }
    }

    private func handleCommit() {
        guard vm.canSave else { return }
        focusedField = nil
        Self.logger.info("[AddFood] QuickAddView.commit tap meal=\(meal.rawValue, privacy: .public)")
        Task {
            let didCommit = await vm.commit(uid: uid)
            if didCommit {
                onClose()
            }
        }
    }
}
