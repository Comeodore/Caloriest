import CaloriestShared
import OSLog
import SwiftUI

struct CustomProductView: View {

    private static let logger: Logger = .caloriest(.addFood)
    private static let maxKcal = 9999
    private static let maxMacro: Double = 999.99

    let prefillName: String?
    @Binding var route: [AddSheetRoute]
    let onAdd: (CartItem) -> Void

    @State private var step = 0
    @State private var name: String
    @State private var brand: String = ""
    @State private var isLiquid = false
    @State private var kcal: Int = 0
    @State private var kcalText: String = ""
    @State private var protein: Double = 0
    @State private var fat: Double = 0
    @State private var carbs: Double = 0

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
            }
            .scrollDismissesKeyboard(.interactively)
            .scrollIndicators(.hidden)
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

    private var canAdvance: Bool {
        step == 0 ? !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty : kcal > 0
    }

    private var identityStep: some View {
        VStack(spacing: 0) {
            eyebrow("Name")
            CaloriesCardSurface(padding: 0) {
                HStack(spacing: 8) {
                    PencilIcon(size: 17, color: AppColor.textSecondary)
                    QuickAddNameField(
                        text: $name,
                        placeholder: "e.g. Homemade granola",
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
                    TextField("0", text: $kcalText)
                        .font(.system(size: 15, weight: .semibold, design: .rounded).monospacedDigit())
                        .foregroundStyle(AppColor.textPrimary)
                        .multilineTextAlignment(.trailing)
                        .keyboardType(.numberPad)
                        .frame(width: 76)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill(AppColor.bgTint)
                        )
                        .accessibilityLabel("Calories")
                        .accessibilityIdentifier("addFoodSheet.custom.kcal")
                        .onChange(of: kcalText) { _, newValue in
                            let sanitized = String(newValue.digitsOnly.prefix(4))
                            if sanitized != newValue { kcalText = sanitized }
                            kcal = min(Int(sanitized) ?? 0, Self.maxKcal)
                        }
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
                        identifier: "addFoodSheet.custom.protein",
                        separator: false
                    )
                    macroRow(tint: AppColor.accentFat, label: "Fat", value: $fat, identifier: "addFoodSheet.custom.fat", separator: true)
                    macroRow(
                        tint: AppColor.accentCarbs,
                        label: "Carbs",
                        value: $carbs,
                        identifier: "addFoodSheet.custom.carbs",
                        separator: true
                    )
                }
            }
        }
    }

    private func macroRow(tint: Color, label: String, value: Binding<Double>, identifier: String, separator: Bool) -> some View {
        CustomMacroField(tint: tint, label: label, value: value, identifier: identifier, showsSeparator: separator)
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
            step = 1
        } else {
            handleAdd()
        }
    }

    private func handleAdd() {
        dismissKeyboard()
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedBrand = brand.trimmingCharacters(in: .whitespacesAndNewlines)
        let per100 = CachedMacros(kcal: Double(kcal), p: protein, f: fat, c: carbs)
        let selected = SelectedFood(
            name: trimmedName,
            brand: trimmedBrand.isEmpty ? nil : trimmedBrand,
            per100g: per100,
            defaultServingG: 100,
            servingName: nil,
            emoji: nil,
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
            step = 0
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
    }

    private func sanitize(_ raw: String) -> String {
        let normalized = raw.replacingOccurrences(of: ",", with: ".")
        let allowed = normalized.filter { $0.isNumber || $0 == "." }
        if let dotIndex = allowed.firstIndex(of: ".") {
            let head = String(allowed[..<dotIndex]).digitsOnly.prefix(Self.maxIntDigits)
            let tail = String(allowed[allowed.index(after: dotIndex)...]).digitsOnly.prefix(Self.precision)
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
