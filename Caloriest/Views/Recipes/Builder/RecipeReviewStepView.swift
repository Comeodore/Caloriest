import SwiftUI
import UIKit

struct RecipeReviewStepView: View {

    let draft: RecipeDraftViewModel
    let onBack: () -> Void
    let onSave: () -> Void

    @State private var cookedFocused: Bool = false
    @State private var confirmsCookedWeight: Bool = false
    @State private var hint: FormHint?

    var body: some View {
        VStack(spacing: 0) {
            SheetHeader(
                title: String(localized: "Review"),
                leading: .back(onTap: handleBack)
            )
            RecipeStepProgress(step: 3)
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    RecipeFieldLabel(String(localized: "Weight after cooking · optional"))
                    cookedWeightCard
                    cookedCaption
                    RecipeFieldLabel(String(localized: "What will be saved"))
                        .padding(.top, 22)
                    RecipePreviewCard(draft: draft)
                    RecipeFieldCaption(loggingText)
                    if draft.isEditing {
                        RecipeFieldCaption("Past diary entries keep their logged values.")
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, RecipeStepProgress.gapBelow)
                .padding(.bottom, 24)
            }
            .scrollBounceBehavior(.basedOnSize)
            .scrollDismissesKeyboard(.interactively)
            .scrollIndicators(.hidden)
            .formBottomBar {
                KeyboardBar(isTyping: cookedFocused) { saveButton }
            }
        }
        .hintOnProblem(outOfRangeProblem, in: $hint)
        .hintOnProblem(draft.saveError?.localizedDescription, in: $hint)
        .background(KeyboardDismissLayer(backdrop: OnbBackground()))
        .hintToast($hint)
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
        FormMainButton(
            title: draft.saving ? String(localized: "Saving…") : String(localized: "Save recipe"),
            problem: blockingProblem,
            isBusy: draft.saving,
            onBlocked: { cookedFocused = true },
            onTap: handleSave
        )
    }

    private var blockingProblem: String? {
        draft.canSave ? nil : cookedLimit.message
    }

    private var cookedWeightCard: some View {
        GlassSurface(radius: Radius.card, padding: 0) {
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 1) {
                    Text("Final weight")
                        .font(AppFont.rowTitle)
                        .kerning(-0.24)
                        .foregroundStyle(AppColor.textPrimary)
                    Text(cookedComparison)
                        .font(AppFont.caption1.monospacedDigit())
                        .foregroundStyle(AppColor.textSecondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                        .contentTransition(.opacity)
                        .animation(AppMotion.ease(duration: AppMotion.Duration.recipeFocusRing), value: weightLost)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                CookedWeightField(draft: draft, cookedFocused: $cookedFocused)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .contentShape(Rectangle())
            .onTapGesture {
                cookedFocused = true
            }
        }
    }

    private var weightLost: Double? {
        guard let typed = draft.cookedDraftValue, draft.rawWeight > typed else { return nil }
        return draft.rawWeight - typed
    }

    private var cookedComparison: String {
        guard let weightLost else {
            return String(localized: "\(weightText(draft.rawWeight)) before cooking")
        }
        return String(localized: "\(weightText(weightLost)) less than before cooking")
    }

    private var cookedCaption: some View {
        RecipeFieldCaption(cookedCaptionText)
            .frame(minHeight: cookedCaptionHeight, alignment: .top)
    }

    private var cookedCaptionHeight: CGFloat {
        ceil(UIFont.systemFont(ofSize: 13).lineHeight * 2) + RecipeFieldCaption.topPadding
    }

    private var cookedLimit: NumericLimit {
        .cookedWeight(isLiquid: draft.isLiquid)
    }

    private var outOfRangeProblem: String? {
        guard draft.cookedProblem == .outOfRange, draft.showsCookedProblem(whileTyping: cookedFocused) else { return nil }
        return cookedLimit.message
    }

    private var cookedQuestionTitle: LocalizedStringKey {
        "Is \(weightText(draft.cookedDraftValue ?? 0)) after cooking right?"
    }

    private var cookedCaptionText: LocalizedStringKey {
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

    private var loggingText: LocalizedStringKey {
        guard let cooked = draft.cookedWeightG else {
            return "In the diary you add the whole recipe at once."
        }
        let kcal = Quantity.kcal(draft.totals.kcal)
        return draft.isLiquid
            ? "In the diary you enter the ml you drink. The whole recipe is \(weightText(cooked)), \(kcal)."
            : "In the diary you enter the grams you eat. The whole recipe is \(weightText(cooked)), \(kcal)."
    }

    private func handleBack() {
        Keyboard.dismiss()
        draft.finishCookedWeight()
        onBack()
    }

    private func handleSave() {
        Keyboard.dismiss()
        draft.finishCookedWeight()
        if draft.needsCookedConfirmation {
            confirmsCookedWeight = true
        } else {
            onSave()
        }
    }
}

private struct RecipePreviewCard: View {

    private static let countAnimation = AppMotion.easeOutCubic(duration: AppMotion.Duration.recipePreviewTween)

    let draft: RecipeDraftViewModel

    var body: some View {
        GlassSurface(radius: Radius.card, padding: 14) {
            VStack(alignment: .leading, spacing: 14) {
                summary
                HairlineSeparator()
                calories
                HairlineSeparator()
                MacroColumns(macros: shownMacros)
            }
        }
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
    }

    private var calories: some View {
        VStack(alignment: .leading, spacing: 0) {
            AnimatedCountLabel(text: basisText, font: AppFont.sectionLabel, color: AppColor.textSecondary)
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                AnimatedNumber(
                    value: shownMacros.kcal,
                    animation: Self.countAnimation,
                    font: AppFont.heroRemaining,
                    kerning: -1.2,
                    opticalFont: AppUIFont.heroNumber
                ) { KcalFormat.plain($0) }
                    .padding(
                        .trailing,
                        AppUIFont.heroNumber.opticalShift(of: KcalFormat.plain(shownMacros.kcal))
                    )
                    .animation(Self.countAnimation, value: shownMacros.kcal)
                Text("kcal")
                    .font(AppFont.body)
                    .foregroundStyle(AppColor.textSecondary)
            }
        }
    }

    private var basisText: String {
        draft.isFixed
            ? String(localized: "Whole recipe")
            : String(localized: "Per \(Quantity.amount(100, isLiquid: draft.isLiquid))")
    }

    private var shownMacros: CachedMacros {
        draft.isFixed ? draft.totals : draft.per100g
    }
}

private struct CookedWeightField: View {

    let draft: RecipeDraftViewModel
    @Binding var cookedFocused: Bool

    @State private var text: String

    init(draft: RecipeDraftViewModel, cookedFocused: Binding<Bool>) {
        self.draft = draft
        _cookedFocused = cookedFocused
        _text = State(initialValue: draft.cookedWeightText)
    }

    var body: some View {
        NumericChipField(
            text: $text,
            isFocused: $cookedFocused,
            limit: .cookedWeight(isLiquid: draft.isLiquid),
            font: AppUIFont.amountField,
            unit: MacroFormat.unitShort(isLiquid: draft.isLiquid),
            unitFont: UIFont.systemFont(ofSize: 15),
            isInvalid: draft.showsCookedProblem(whileTyping: cookedFocused),
            placeholder: "—",
            cornerRadius: Radius.input,
            horizontalPadding: 10,
            verticalPadding: 10
        ) { draft.setCookedText($0) }
        .onChange(of: draft.cookedWeightText) { _, newValue in
            if newValue != text {
                text = newValue
            }
        }
    }
}
