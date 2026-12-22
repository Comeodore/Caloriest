import SwiftUI
import UIKit

struct RecipeReviewStepView: View {

    let draft: RecipeDraftViewModel
    let onBack: () -> Void
    let onSave: () -> Void

    @State private var cookedFocused: Bool = false
    @State private var confirmsCookedWeight: Bool = false

    var body: some View {
        VStack(spacing: 0) {
            SheetHeader(
                title: String(localized: "Review"),
                leading: .back(onTap: handleBack),
                topPadding: 6
            )
            RecipeStepProgress(step: 3)
            FormHintLine(hint: saveProblem)
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    RecipeFieldLabel(String(localized: "Weight after cooking · optional"))
                    cookedWeightCard
                    cookedFooterCaption
                    RecipeFieldLabel(String(localized: "What will be saved"))
                        .padding(.top, 22)
                    RecipePreviewCard(draft: draft)
                    if draft.isEditing {
                        editModeFooter
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, RecipeStepProgress.gapBelow)
                .padding(.bottom, 24)
            }
            .scrollBounceBehavior(.basedOnSize)
            .scrollDismissesKeyboard(.interactively)
            .scrollIndicators(.hidden)
            .safeAreaInset(edge: .bottom) {
                VStack(spacing: 0) {
                    KeyboardDismissButton(visible: cookedFocused, onTap: dismissKeyboard)
                    saveButton
                }
            }
        }
        .movesWithHint(saveProblem)
        .background(tapOutsideDismissLayer)
        .toolbar(.hidden, for: .navigationBar)
        .sensoryFeedback(.warning, trigger: draft.cookedProblemPulse)
        .onChange(of: cookedFocused) { _, isFocused in
            if !isFocused {
                draft.finishCookedWeight()
            }
        }
        .alert(cookedQuestionTitle, isPresented: $confirmsCookedWeight) {
            Button("Save") { onSave() }
            Button("Change", role: .cancel) { cookedFocused = true }
        } message: {
            Text("The ingredients weigh \(weightText(draft.rawWeight)) before cooking.")
        }
    }

    private var saveButton: some View {
        Button(action: handleSave) {
            RecipeMainButtonLabel(
                title: draft.saving ? String(localized: "Saving…") : String(localized: "Save recipe"),
                isBusy: draft.saving
            )
        }
        .buttonStyle(.plain)
        .disabled(!draft.canSave || draft.saving)
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
    }

    private static let thermoBadgeSize: CGFloat = 44

    private var cookedWeightCard: some View {
        GlassSurface(radius: Radius.recipeListCard, padding: 0) {
            HStack(alignment: .center, spacing: 12) {
                thermometerBadge
                    .frame(width: cookedSideWidth, alignment: .leading)
                CookedWeightField(
                    draft: draft,
                    cookedFocused: $cookedFocused,
                    dishUnit: dishUnit
                )
                .frame(maxWidth: .infinity)
                deltaSlot
                    .frame(width: cookedSideWidth, alignment: .trailing)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .contentShape(Rectangle())
            .onTapGesture {
                cookedFocused = true
            }
        }
    }

    private var thermometerBadge: some View {
        Image(systemName: "thermometer.medium")
            .font(.system(size: 22))
            .foregroundStyle(thermometerTint)
            .frame(width: Self.thermoBadgeSize, height: Self.thermoBadgeSize)
            .background(
                RoundedRectangle(cornerRadius: Radius.recipeThermoBadge, style: .continuous)
                    .fill(thermometerBadgeFill)
            )
            .animation(
                AppMotion.ease(duration: AppMotion.Duration.recipeFocusRing),
                value: showsCookedProblem
            )
            .animation(
                AppMotion.ease(duration: AppMotion.Duration.recipeFocusRing),
                value: cookedHasValue
            )
    }

    private var thermometerTint: Color {
        if showsCookedProblem {
            return AppColor.destructive
        }
        return cookedHasValue ? AppColor.accentWarn : AppColor.textTertiary
    }

    private var thermometerBadgeFill: Color {
        if showsCookedProblem {
            return AppColor.destructive.opacity(0.14)
        }
        return cookedHasValue ? AppColor.accentWarn.opacity(0.14) : AppColor.bgTint
    }

    private var cookedHasValue: Bool {
        draft.cookedDraftValue != nil
    }

    private var deltaSlot: some View {
        ZStack(alignment: .trailing) {
            if let delta = cookedDelta, delta < 0 {
                deltaChip(delta)
            }
        }
        .frame(width: deltaSlotWidth, alignment: .trailing)
        .animation(AppMotion.ease(duration: AppMotion.Duration.recipeFocusRing), value: cookedDelta)
    }

    private var cookedDelta: Double? {
        guard let typed = draft.cookedDraftValue, draft.rawWeight > 0 else { return nil }
        return typed - draft.rawWeight
    }

    private var deltaSlotWidth: CGFloat {
        let sample = "\(String(repeating: "9", count: RecipeDraftViewModel.maxCookedDigits)) \(dishUnit)"
        let textWidth = (sample as NSString)
            .size(withAttributes: [.font: UIFont.systemFont(ofSize: 12, weight: .semibold)])
            .width
        return ceil(textWidth) + 33
    }

    private var cookedSideWidth: CGFloat {
        max(Self.thermoBadgeSize, deltaSlotWidth)
    }

    private func deltaChip(_ delta: Double) -> some View {
        let tint = AppColor.accentWarn
        return HStack(spacing: 3) {
            DeltaTriangle(pointingUp: false)
                .fill(tint)
                .frame(width: 8, height: 7)
            Text(Quantity.amount(abs(delta).rounded(), isLiquid: draft.isLiquid))
                .font(AppFont.inlineBadge.monospacedDigit())
        }
        .foregroundStyle(tint)
        .padding(.horizontal, 9)
        .padding(.vertical, 4)
        .background(
            Capsule()
                .fill(tint.opacity(0.14))
        )
        .lineLimit(1)
        .fixedSize()
    }

    private var cookedFooterCaption: some View {
        Text(cookedCaptionText)
            .font(.system(size: 12.5))
            .kerning(-0.05)
            .foregroundStyle(showsCookedProblem ? AppColor.destructive : AppColor.textTertiary)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, minHeight: cookedCaptionHeight, alignment: .center)
            .multilineTextAlignment(.center)
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .animation(
                AppMotion.ease(duration: AppMotion.Duration.recipeFocusRing),
                value: showsCookedProblem
            )
    }

    private var cookedCaptionHeight: CGFloat {
        ceil(UIFont.systemFont(ofSize: 12.5).lineHeight * 2)
    }

    private var showsCookedProblem: Bool {
        draft.showsCookedProblem(whileTyping: cookedFocused)
    }

    private var cookedQuestionTitle: LocalizedStringKey {
        "Is \(weightText(draft.cookedDraftValue ?? 0)) after cooking right?"
    }

    private var cookedCaptionText: LocalizedStringKey {
        if showsCookedProblem {
            if draft.cookedProblem == .outOfRange {
                return "The largest weight is \(weightText(RecipeMath.cookedWeightRange.upperBound))."
            }
            return "Far from the \(weightText(draft.rawWeight)) of ingredients. Check the number."
        }
        if draft.cookedWeightIsStale {
            return "The ingredients have changed. Is this weight still right?"
        }
        return draft.isLiquid
            ? "Measure the finished dish to log it by ml.\nThe pot holds \(weightText(1450)), you drink \(weightText(300))."
            : "Weigh the finished dish to log it by grams.\nThe pot holds \(weightText(1450)), you eat \(weightText(300))."
    }

    private func weightText(_ grams: Double) -> String {
        Quantity.amount(grams.rounded(), isLiquid: draft.isLiquid)
    }

    private var editModeFooter: some View {
        Text("Past diary entries keep their logged values.")
            .font(.system(size: 12.5))
            .kerning(-0.05)
            .foregroundStyle(AppColor.textTertiary)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 4)
            .padding(.top, 14)
    }

    private var saveProblem: FormHint? {
        draft.saveError.map { .problem($0.localizedDescription) }
    }

    private var dishUnit: String {
        MacroFormat.unitShort(isLiquid: draft.isLiquid)
    }

    private var tapOutsideDismissLayer: some View {
        OnbBackground()
            .ignoresSafeArea()
            .contentShape(Rectangle())
            .onTapGesture {
                dismissKeyboard()
            }
    }

    private func handleBack() {
        dismissKeyboard()
        draft.finishCookedWeight()
        onBack()
    }

    private func handleSave() {
        dismissKeyboard()
        draft.finishCookedWeight()
        if draft.needsCookedConfirmation {
            confirmsCookedWeight = true
        } else {
            onSave()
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

struct RecipePreviewCard: View {

    let draft: RecipeDraftViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            summary
            HairlineSeparator()
                .padding(.vertical, 12)
            overlineRow
            heroKcal
                .padding(.top, 7)
            HairlineSeparator()
                .padding(.top, 12)
                .padding(.bottom, 10)
            macroRow
            loggingNote
                .padding(.top, 12)
        }
        .padding(.horizontal, 18)
        .padding(.top, 14)
        .padding(.bottom, 15)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(washBackground)
        .glassSurfaceBackground(radius: Radius.recipePreviewCard)
    }

    private var washBackground: some View {
        ZStack {
            LinearGradient(
                colors: [
                    AppColor.accentCarbs.opacity(0.24),
                    AppColor.accentSystem.opacity(0.16)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            RadialGradient(
                colors: [
                    AppColor.accentCalories.opacity(0.32),
                    AppColor.accentCalories.opacity(0)
                ],
                center: UnitPoint(x: 0.18, y: 0.45),
                startRadius: 0,
                endRadius: 170
            )
        }
    }

    private var overlineRow: some View {
        AnimatedCountLabel(
            text: overlineText,
            font: AppFont.eyebrow,
            color: AppColor.textSecondary,
            kerning: 0.55
        )
    }

    private var overlineText: String {
        draft.isFixed
            ? String(localized: "Whole recipe").uppercased()
            : String(localized: "Per \(Quantity.amount(100, isLiquid: draft.isLiquid))").uppercased()
    }

    private var summary: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(draft.name.trimmed)
                .font(AppFont.headline)
                .foregroundStyle(AppColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            Text("Ingredients: \(draft.rows.count) · \(Quantity.amount(draft.rawWeight.rounded(), isLiquid: draft.isLiquid)) before cooking")
                .font(AppFont.footnote)
                .foregroundStyle(AppColor.textSecondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var loggingNote: some View {
        Text(loggingText)
            .font(AppFont.footnote)
            .foregroundStyle(AppColor.textSecondary)
            .fixedSize(horizontal: false, vertical: true)
            .contentTransition(.opacity)
            .animation(AppMotion.ease(duration: AppMotion.Duration.recipeFocusRing), value: draft.isFixed)
    }

    private var loggingText: String {
        guard let cooked = draft.cookedWeightG else {
            return String(localized: "In the diary you add the whole recipe at once.")
        }
        let weight = Quantity.amount(cooked.rounded(), isLiquid: draft.isLiquid)
        let kcal = KcalFormat.plain(draft.totals.kcal)
        return draft.isLiquid
            ? String(localized: "In the diary you enter the ml you drink. The whole recipe is \(weight), \(kcal) kcal.")
            : String(localized: "In the diary you enter the grams you eat. The whole recipe is \(weight), \(kcal) kcal.")
    }

    private var heroKcal: some View {
        HStack(alignment: .firstTextBaseline, spacing: 7) {
            AnimatedNumber(
                value: shownMacros.kcal,
                animation: AppMotion.easeOutCubic(duration: AppMotion.Duration.recipePreviewTween),
                font: .system(size: 54, weight: .bold, design: .rounded),
                kerning: -1.4
            ) { value in
                KcalFormat.plain(value)
            }
            Text("kcal")
                .font(.system(size: 17, weight: .medium))
                .kerning(-0.43)
                .foregroundStyle(AppColor.textSecondary)
        }
    }

    private var macroRow: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 0) {
                proteinColumn
                Spacer(minLength: 8)
                fatColumn
                Spacer(minLength: 8)
                carbsColumn
            }
            VStack(alignment: .leading, spacing: 8) {
                proteinColumn
                fatColumn
                carbsColumn
            }
        }
    }

    private var proteinColumn: some View {
        macroColumn(label: String(localized: "Protein"), tint: AppColor.accentProtein, value: shownMacros.p)
    }

    private var fatColumn: some View {
        macroColumn(label: String(localized: "Fat"), tint: AppColor.accentFat, value: shownMacros.f)
    }

    private var carbsColumn: some View {
        macroColumn(label: String(localized: "Carbs"), tint: AppColor.accentCarbs, value: shownMacros.c)
    }

    private func macroColumn(label: String, tint: Color, value: Double) -> some View {
        HStack(alignment: .center, spacing: 6) {
            Circle()
                .fill(tint)
                .frame(width: 7, height: 7)
            Text(label)
                .font(AppFont.caption1)
                .kerning(-0.05)
                .foregroundStyle(AppColor.textSecondary)
            HStack(alignment: .firstTextBaseline, spacing: 1) {
                AnimatedNumber(
                    value: value,
                    animation: AppMotion.easeOutCubic(duration: AppMotion.Duration.recipePreviewTween),
                    font: Font.system(size: 15, weight: .bold, design: .rounded)
                ) { number in
                    MacroFormat.grams(number).formatted()
                }
                Text("g")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(AppColor.textSecondary)
            }
        }
    }

    private var shownMacros: CachedMacros {
        draft.isFixed ? draft.totals : draft.per100g
    }

    private var dishUnit: String {
        MacroFormat.unitShort(isLiquid: draft.isLiquid)
    }
}

private struct CookedWeightField: View {

    let draft: RecipeDraftViewModel
    @Binding var cookedFocused: Bool
    let dishUnit: String

    @State private var text: String

    init(draft: RecipeDraftViewModel, cookedFocused: Binding<Bool>, dishUnit: String) {
        self.draft = draft
        _cookedFocused = cookedFocused
        self.dishUnit = dishUnit
        _text = State(initialValue: draft.cookedWeightText)
    }

    var body: some View {
        VStack(spacing: 2) {
            NumericTextField(
                text: $text,
                isFocused: $cookedFocused,
                maxIntDigits: RecipeDraftViewModel.maxCookedDigits,
                precision: 1,
                font: AppUIFont.cookedWeightHero,
                textColor: UIColor(valueColor),
                tintColor: UIColor(AppColor.accentSystem),
                width: fieldWidth,
                alignment: .center,
                placeholder: "—",
                kerning: -0.6
            ) { draft.setCookedText($0) }
                .frame(width: fieldWidth)
                .animation(
                    AppMotion.ease(duration: AppMotion.Duration.recipeFocusRing),
                    value: draft.showsCookedProblem(whileTyping: cookedFocused)
                )
                .onChange(of: draft.cookedWeightText) { _, newValue in
                    if newValue != text {
                        text = newValue
                    }
                }
            Text("Final weight (\(dishUnit))")
                .font(AppFont.caption1)
                .kerning(-0.05)
                .foregroundStyle(AppColor.textTertiary)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity)
    }

    private var valueColor: Color {
        draft.showsCookedProblem(whileTyping: cookedFocused) ? AppColor.destructive : AppColor.textPrimary
    }

    private var fieldWidth: CGFloat {
        let typed = String(text.map { $0.isNumber ? "8" : $0 })
        let widest = [typed, "888"]
            .map { ($0 as NSString).size(withAttributes: [.font: AppUIFont.cookedWeightHero, .kern: -0.6]).width }
            .max() ?? 0
        return ceil(widest) + 4
    }
}

private struct DeltaTriangle: Shape {

    let pointingUp: Bool

    func path(in rect: CGRect) -> Path {
        var path = Path()
        if pointingUp {
            path.move(to: CGPoint(x: rect.midX, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
            path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        } else {
            path.move(to: CGPoint(x: rect.minX, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.midX, y: rect.maxY))
        }
        path.closeSubpath()
        return path
    }
}
