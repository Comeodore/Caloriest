import CaloriestShared
import OSLog
import SwiftUI

struct CustomProductView: View {

    private static let logger: Logger = .caloriest(.addFood)
    private static let maxKcal: Double = 9999.9

    let prefillName: String?
    @Binding var route: [AddSheetRoute]
    let onAdd: (CartItem) -> Void

    @State private var step = 0
    @State private var stepForward = true
    @State private var name: String
    @State private var brand: String = ""
    @State private var isLiquid = false
    @State private var kcal: Double = 0
    @State private var kcalText: String = ""
    @State private var protein: Double = 0
    @State private var fat: Double = 0
    @State private var carbs: Double = 0
    @State private var nameFocused = false
    @State private var brandFocused = false
    @State private var kcalFocused = false
    @State private var proteinFocused = false
    @State private var fatFocused = false
    @State private var carbsFocused = false

    init(prefillName: String?, route: Binding<[AddSheetRoute]>, onAdd: @escaping (CartItem) -> Void) {
        self.prefillName = prefillName
        self._route = route
        self.onAdd = onAdd
        self._name = State(initialValue: prefillName ?? "")
    }

    var body: some View {
        VStack(spacing: 0) {
            AddFoodSheetHeader(
                title: "New product",
                leading: .back { handleBack() },
                doneTitle: step == 0 ? "Next" : "Add",
                doneEnabled: canAdvance,
                onDone: handlePrimary
            )
            ScrollView {
                VStack(spacing: 0) {
                    if step == 0 {
                        identityStep
                    } else {
                        nutritionStep
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 24)
                .id(step)
                .transition(stepTransition)
            }
            .scrollDismissesKeyboard(.interactively)
            .scrollIndicators(.hidden)
            .scrollClipDisabled()
            .safeAreaInset(edge: .bottom) {
                KeyboardDismissButton(visible: anyFieldFocused, onTap: dismissKeyboard)
            }
        }
        .background(tapDismissLayer)
        .toolbar(.hidden, for: .navigationBar)
        .onAppear {
            Self.logger.info("[AddFood] CustomProductView.appear step=\(step, privacy: .public)")
        }
        .onDisappear {
            Self.logger.info("[AddFood] CustomProductView.disappear")
        }
    }

    private var stepTransition: AnyTransition {
        .asymmetric(
            insertion: .move(edge: stepForward ? .trailing : .leading).combined(with: .opacity),
            removal: .move(edge: stepForward ? .leading : .trailing).combined(with: .opacity)
        )
    }

    private var canAdvance: Bool {
        step == 0 ? !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty : kcal > 0
    }

    private var kcalFieldWidth: CGFloat {
        let measured = ("8888.8" as NSString)
            .size(withAttributes: [.font: AppUIFont.macroField])
            .width
        return ceil(measured) + 2
    }

    private var identityStep: some View {
        VStack(spacing: 0) {
            eyebrow("Name")
            CaloriesCardSurface(padding: 0) {
                HStack(spacing: 8) {
                    Image(systemName: "pencil")
                        .font(.system(size: 17, weight: .medium))
                        .foregroundStyle(AppColor.textSecondary)
                    QuickAddNameField(
                        text: $name,
                        placeholder: "e.g. Homemade granola",
                        isFocused: $nameFocused,
                        accessibilityIdentifier: "addFoodSheet.custom.name",
                        focusOnAppear: true,
                        autoFocusDelayMs: 520
                    )
                    .frame(maxWidth: .infinity)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
            }
            eyebrow("Brand · optional")
            CaloriesCardSurface(padding: 0) {
                QuickAddNameField(
                    text: $brand,
                    placeholder: "e.g. Trader Joe's",
                    isFocused: $brandFocused,
                    accessibilityIdentifier: "addFoodSheet.custom.brand"
                )
                .frame(maxWidth: .infinity)
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
            }
            eyebrow("Measured in")
            CaloriesCardSurface(padding: 16) {
                unitSegmented
            }
        }
    }

    private var unitSegmented: some View {
        HStack(spacing: 0) {
            unitButton(label: "g", selected: !isLiquid) { isLiquid = false }
            unitButton(label: "ml", selected: isLiquid) { isLiquid = true }
        }
        .padding(2)
        .background(
            RoundedRectangle(cornerRadius: Radius.segmentedOuter, style: .continuous)
                .fill(AppColor.bgTint)
        )
    }

    private func unitButton(label: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(label)
                .font(.system(size: 14, weight: selected ? .semibold : .medium, design: .default))
                .foregroundStyle(AppColor.textPrimary)
                .frame(maxWidth: .infinity)
                .frame(height: 30)
                .background(
                    RoundedRectangle(cornerRadius: Radius.segmentedThumb, style: .continuous)
                        .fill(selected ? AppColor.segmentThumb : .clear)
                )
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("addFoodSheet.custom.unit.\(label)")
    }

    private var nutritionStep: some View {
        VStack(spacing: 0) {
            Text("Per 100 \(isLiquid ? "ml" : "g")")
                .font(.system(size: 15, weight: .bold, design: .default))
                .kerning(-0.3)
                .foregroundStyle(AppColor.textPrimary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 4)
                .padding(.bottom, 8)
            CaloriesCardSurface(padding: 0) {
                HStack(spacing: 12) {
                    Circle()
                        .fill(AppColor.accentCalories)
                        .frame(width: 8, height: 8)
                    Text("Calories")
                        .font(AppFont.subhead)
                        .kerning(-0.24)
                        .foregroundStyle(AppColor.textPrimary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    NumericTextField(
                        text: $kcalText,
                        isFocused: $kcalFocused,
                        maxIntDigits: 4,
                        precision: 1,
                        font: AppUIFont.macroField,
                        textColor: UIColor(AppColor.textPrimary),
                        tintColor: UIColor(AppColor.accentSystem),
                        width: kcalFieldWidth,
                        placeholder: "0",
                        accessibilityIdentifier: "addFoodSheet.custom.kcal",
                        accessibilityLabel: "Calories"
                    ) { kcal = min(Double($0) ?? 0, Self.maxKcal) }
                        .frame(width: kcalFieldWidth)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill(AppColor.bgTint)
                        )
                    Text("kcal")
                        .font(AppFont.footnote)
                        .foregroundStyle(AppColor.textSecondary)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
            }
            eyebrow("Macros · optional")
            CaloriesCardSurface(padding: 0) {
                VStack(spacing: 0) {
                    macroRow(
                        tint: AppColor.accentProtein,
                        label: "Protein",
                        value: $protein,
                        focused: $proteinFocused,
                        identifier: "addFoodSheet.custom.protein",
                        separator: false
                    )
                    macroRow(
                        tint: AppColor.accentFat,
                        label: "Fat",
                        value: $fat,
                        focused: $fatFocused,
                        identifier: "addFoodSheet.custom.fat",
                        separator: true
                    )
                    macroRow(
                        tint: AppColor.accentCarbs,
                        label: "Carbs",
                        value: $carbs,
                        focused: $carbsFocused,
                        identifier: "addFoodSheet.custom.carbs",
                        separator: true
                    )
                }
            }
        }
    }

    private func macroRow(
        tint: Color,
        label: String,
        value: Binding<Double>,
        focused: Binding<Bool>,
        identifier: String,
        separator: Bool
    ) -> some View {
        CustomMacroField(
            tint: tint,
            label: label,
            value: value,
            focused: focused,
            identifier: identifier,
            showsSeparator: separator
        )
    }

    private var anyFieldFocused: Bool {
        nameFocused || brandFocused || kcalFocused || proteinFocused || fatFocused || carbsFocused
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
            .padding(.top, 16)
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

    private func handlePrimary() {
        guard canAdvance else { return }
        if step == 0 {
            Self.logger.info("[AddFood] CustomProductView.next")
            dismissKeyboard()
            stepForward = true
            withAnimation(AppMotion.standard(duration: AppMotion.Duration.onbFwd)) {
                step = 1
            }
        } else {
            handleAdd()
        }
    }

    private func handleAdd() {
        dismissKeyboard()
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedBrand = brand.trimmingCharacters(in: .whitespacesAndNewlines)
        let per100 = CachedMacros(kcal: kcal, p: protein, f: fat, c: carbs)
        let selected = SelectedFood(
            name: trimmedName,
            brand: trimmedBrand.isEmpty ? nil : trimmedBrand,
            per100g: per100,
            defaultServingG: 100,
            servingName: nil,
            emoji: nil,
            imageURL: nil,
            isLiquid: isLiquid,
            provenance: .custom(localId: UUID().uuidString)
        )
        Self.logger.info("[AddFood] CustomProductView.add name=\(trimmedName, privacy: .public) kcal=\(kcal, privacy: .public)")
        onAdd(.food(selected))
        popToRoot()
    }

    private func handleBack() {
        dismissKeyboard()
        if step == 1 {
            stepForward = false
            withAnimation(AppMotion.standard(duration: AppMotion.Duration.onbBwd)) {
                step = 0
            }
            return
        }
        popToRoot()
    }

    private func popToRoot() {
        guard !route.isEmpty else { return }
        route.removeLast()
    }
}

private struct CustomMacroField: View {

    private static let precision = 1
    private static let maxIntDigits = 3
    private static let maximum: Double = 999.9

    let tint: Color
    let label: String
    @Binding var value: Double
    @Binding var focused: Bool
    let identifier: String
    let showsSeparator: Bool

    @State private var draft: String = ""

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
            NumericTextField(
                text: $draft,
                isFocused: $focused,
                maxIntDigits: Self.maxIntDigits,
                precision: Self.precision,
                font: AppUIFont.macroField,
                textColor: UIColor(AppColor.textPrimary),
                tintColor: UIColor(AppColor.accentSystem),
                width: fieldWidth,
                placeholder: "0",
                accessibilityIdentifier: identifier,
                accessibilityLabel: label,
                onChange: { evaluateLive($0) },
                onCommit: commit
            )
            .frame(width: fieldWidth)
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
        .onAppear {
            draft = value > 0 ? format(value) : ""
        }
    }

    private func evaluateLive(_ sanitized: String) {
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

    private var fieldWidth: CGFloat {
        let measured = ("888.8" as NSString)
            .size(withAttributes: [.font: AppUIFont.macroField])
            .width
        return ceil(measured) + 2
    }
}
