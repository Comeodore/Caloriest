import CaloriestShared
import OSLog
import SwiftUI

struct QuickAddView: View {

    private static let logger = Logger(subsystem: "com.caloriest.app", category: "AddFood")

    let meal: Meal
    let uid: String
    @Binding var route: [AddSheetRoute]
    let onClose: () -> Void

    @State private var vm: QuickAddViewModel
    @Environment(\.dismiss) private var dismiss
    @FocusState private var focusedField: Field?

    enum Field: Hashable {
        case kcal, protein, fat, carbs, name
    }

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
                doneTitle: "Save",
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
        .safeAreaInset(edge: .bottom, spacing: 0) {
            addToMealBar
        }
        .toolbar(.hidden, for: .navigationBar)
        .toolbar {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()
                Button("Done") {
                    Self.logger.info("[AddFood] QuickAddView.keyboardDone meal=\(meal.rawValue, privacy: .public)")
                    focusedField = nil
                }
                .accessibilityIdentifier(AccessibilityID.AddFoodSheet.QuickAdd.keyboardDoneButton)
            }
        }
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
                    .font(.system(size: 11, weight: .semibold, design: .default))
                    .kerning(0.6)
                    .foregroundStyle(AppColor.textSecondary)
                HStack(spacing: 10) {
                    stepperButton(
                        decrement: true,
                        identifier: AccessibilityID.AddFoodSheet.QuickAdd.kcalDecrement
                    ) {
                        vm.adjustKcal(by: -10)
                    }
                    TextField("0", text: kcalBinding)
                        .font(AppFont.quickAddKcal)
                        .kerning(-1.6)
                        .foregroundStyle(AppColor.textPrimary)
                        .multilineTextAlignment(.center)
                        .keyboardType(.numberPad)
                        .focused($focusedField, equals: .kcal)
                        .frame(maxWidth: .infinity)
                        .accessibilityLabel("Calories")
                        .accessibilityIdentifier(AccessibilityID.AddFoodSheet.QuickAdd.kcalField)
                    stepperButton(
                        decrement: false,
                        identifier: AccessibilityID.AddFoodSheet.QuickAdd.kcalIncrement
                    ) {
                        vm.adjustKcal(by: 10)
                    }
                }
                .padding(.top, 8)
                Text("kcal")
                    .font(.system(size: 12, weight: .regular, design: .default))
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
                TextField("Required — e.g. Trail mix", text: $vm.name, axis: .vertical)
                    .lineLimit(1...4)
                    .font(.system(size: 17, weight: .regular, design: .default))
                    .kerning(-0.43)
                    .foregroundStyle(AppColor.textPrimary)
                    .focused($focusedField, equals: .name)
                    .accessibilityLabel("Name")
                    .accessibilityIdentifier(AccessibilityID.AddFoodSheet.QuickAdd.nameField)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
        }
    }

    private var addToMealBar: some View {
        Button(action: handleCommit) {
            HStack(spacing: 6) {
                CheckmarkIcon(size: 19, color: AppColor.textOnAccent)
                Text("Add to \(meal.displayName)")
                    .font(.system(size: 17, weight: .semibold, design: .default))
                    .kerning(-0.43)
                    .foregroundStyle(AppColor.textOnAccent)
            }
            .frame(maxWidth: .infinity)
            .frame(height: 56)
            .padding(.horizontal, 24)
        }
        .buttonStyle(QuickAddCtaButtonStyle(disabled: !vm.canSave))
        .disabled(!vm.canSave)
        .accessibilityIdentifier(AccessibilityID.AddFoodSheet.QuickAdd.addToMealButton)
        .padding(.horizontal, 16)
        .padding(.top, 8)
        .padding(.bottom, 12)
        .background(AppColor.bgBase)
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
            .font(.system(size: 11, weight: .semibold, design: .default))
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
                .font(.system(size: 15, weight: .regular, design: .default))
                .kerning(-0.24)
                .foregroundStyle(AppColor.textPrimary)
                .frame(maxWidth: .infinity, alignment: .leading)
            TextField("0", text: binding)
                .font(.system(size: 15, weight: .semibold, design: .rounded).monospacedDigit())
                .foregroundStyle(AppColor.textPrimary)
                .multilineTextAlignment(.trailing)
                .keyboardType(.numberPad)
                .focused($focusedField, equals: field)
                .frame(width: 64)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(AppColor.bgTint)
                )
                .accessibilityLabel(label)
                .accessibilityIdentifier(identifier)
            Text("g")
                .font(.system(size: 13, weight: .regular, design: .default))
                .foregroundStyle(AppColor.textSecondary)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .overlay(alignment: .top) {
            if showsSeparator {
                Rectangle()
                    .fill(AppColor.separator)
                    .frame(height: 0.5)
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

    private static func parseInt(_ raw: String) -> Int {
        let digits = raw.filter(\.isNumber)
        return Int(digits) ?? 0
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

private struct QuickAddCtaButtonStyle: ButtonStyle {

    let disabled: Bool

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(AppColor.accentSystem, in: Capsule())
            .opacity(opacity(pressed: configuration.isPressed))
            .scaleEffect(configuration.isPressed && !disabled ? 0.97 : 1.0)
            .animation(AppMotion.ease(duration: 0.12), value: configuration.isPressed)
            .animation(AppMotion.ease(duration: 0.12), value: disabled)
    }

    private func opacity(pressed: Bool) -> Double {
        if disabled { return 0.4 }
        return pressed ? 0.7 : 1.0
    }
}
