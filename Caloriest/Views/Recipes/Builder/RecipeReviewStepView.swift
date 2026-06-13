import CaloriestShared
import OSLog
import SwiftUI
import UIKit

struct RecipeReviewStepView: View {

    private static let logger: Logger = .caloriest(.recipe)
    private static let cookedFieldFont: UIFont = {
        let base = UIFont.monospacedDigitSystemFont(ofSize: 24, weight: .bold)
        guard let rounded = base.fontDescriptor.withDesign(.rounded) else { return base }
        return UIFont(descriptor: rounded, size: 24)
    }()

    let draft: RecipeDraftViewModel
    let onBack: () -> Void
    let onSave: () -> Void

    @FocusState private var cookedFocused: Bool

    var body: some View {
        VStack(spacing: 0) {
            RecipeEditorHeader(
                title: "Review",
                leading: .back(onTap: handleBack),
                ctaTitle: "Save",
                ctaIdentifier: AccessibilityID.Recipes.Builder.saveButton,
                ctaEnabled: draft.canSave && !draft.saving,
                onCta: handleSave
            )
            RecipeStepProgress(step: 3)
            if let error = draft.saveError {
                saveErrorCaption(error)
            }
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    RecipeFieldLabel("Cooked weight · optional")
                    cookedWeightCard
                    cookedFooterCaption
                    RecipeFieldLabel("Preview · \(draft.name.trimmedNonEmpty ?? "New recipe")")
                        .padding(.top, 22)
                    RecipePreviewCard(draft: draft)
                    if draft.isEditing {
                        editModeFooter
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 24)
            }
            .scrollBounceBehavior(.basedOnSize)
            .scrollDismissesKeyboard(.interactively)
            .scrollIndicators(.hidden)
        }
        .background(tapOutsideDismissLayer)
        .toolbar(.hidden, for: .navigationBar)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(AccessibilityID.Recipes.Builder.reviewStep)
        .sensoryFeedback(.warning, trigger: draft.cookedRevertPulse)
        .onChange(of: cookedFocused) { _, isFocused in
            if !isFocused {
                draft.commitCookedOnBlur()
            }
        }
        .onAppear {
            Self.logger
                .info(
                    "[Recipe] ReviewStep.appear editing=\(draft.isEditing, privacy: .public) cooked=\(draft.cookedWeightG != nil, privacy: .public)"
                )
        }
        .onDisappear {
            Self.logger.info("[Recipe] ReviewStep.disappear")
        }
    }

    private var cookedWeightCard: some View {
        GlassSurface(radius: Radius.recipeListCard, padding: 0) {
            HStack(alignment: .center, spacing: 12) {
                ThermometerIcon(size: 22, color: draft.cookedDraftWarn ? AppColor.destructive : AppColor.accentWarn)
                    .animation(
                        AppMotion.ease(duration: AppMotion.Duration.recipeFocusRing),
                        value: draft.cookedDraftWarn
                    )
                HStack(alignment: .firstTextBaseline, spacing: 5) {
                    TextField("Optional", text: cookedBinding)
                        .font(.system(size: 24, weight: .bold, design: .rounded).monospacedDigit())
                        .kerning(-0.6)
                        .foregroundStyle(cookedValueColor)
                        .keyboardType(.numberPad)
                        .focused($cookedFocused)
                        .frame(width: cookedFieldWidth)
                        .animation(
                            AppMotion.ease(duration: AppMotion.Duration.recipeFocusRing),
                            value: draft.cookedDraftWarn
                        )
                        .accessibilityLabel("Cooked weight")
                        .accessibilityIdentifier(AccessibilityID.Recipes.Builder.cookedWeightField)
                    if draft.cookedDraftValue != nil {
                        Text(dishUnit)
                            .font(AppFont.subhead.weight(.medium))
                            .foregroundStyle(AppColor.textSecondary)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                if let delta = cookedDelta {
                    deltaChip(delta)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .contentShape(Rectangle())
            .onTapGesture {
                Self.logger.info("[Recipe] ReviewStep.cookedCard tap → focus")
                cookedFocused = true
            }
        }
    }

    private var cookedBinding: Binding<String> {
        Binding(
            get: { draft.cookedWeightText },
            set: { draft.setCookedText($0) }
        )
    }

    private var cookedValueColor: Color {
        draft.cookedDraftWarn ? AppColor.destructive : AppColor.textPrimary
    }

    private var cookedFieldWidth: CGFloat {
        let shown = draft.cookedWeightText.isEmpty ? "Optional" : draft.cookedWeightText
        let measured = (shown as NSString)
            .size(withAttributes: [.font: Self.cookedFieldFont, .kern: -0.6])
            .width
        return ceil(measured) + 2
    }

    private var cookedDelta: Double? {
        guard let typed = draft.cookedDraftValue, draft.rawWeight > 0 else { return nil }
        return typed - draft.rawWeight
    }

    private func deltaChip(_ delta: Double) -> some View {
        Text("\(delta >= 0 ? "+" : "−")\(MacroFormat.grams(abs(delta))) \(dishUnit)")
            .font(AppFont.inlineBadge.monospacedDigit())
            .foregroundStyle(AppColor.accentWarn)
            .padding(.horizontal, 9)
            .padding(.vertical, 3)
            .background(
                Capsule()
                    .fill(AppColor.accentWarn.opacity(0.14))
            )
            .lineLimit(1)
            .fixedSize()
    }

    private var cookedFooterCaption: some View {
        Text(cookedCaptionText)
            .font(.system(size: 12.5, weight: .regular))
            .kerning(-0.05)
            .foregroundStyle(draft.cookedDraftWarn ? AppColor.destructive : AppColor.textTertiary)
            .lineSpacing(3)
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .animation(
                AppMotion.ease(duration: AppMotion.Duration.recipeFocusRing),
                value: draft.cookedDraftWarn
            )
            .accessibilityIdentifier(AccessibilityID.Recipes.Builder.cookedWeightCaption)
    }

    private var cookedCaptionText: String {
        if draft.cookedDraftWarn {
            return "That's far from the \(MacroFormat.grams(draft.rawWeight)) \(dishUnit) of ingredients — check the unit."
        }
        return "Did the dish change weight after cooking? Weigh it and enter the final weight."
    }

    private var editModeFooter: some View {
        Text("Past diary entries keep their logged values.")
            .font(.system(size: 12.5, weight: .regular))
            .kerning(-0.05)
            .foregroundStyle(AppColor.textTertiary)
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 4)
            .padding(.top, 14)
    }

    private func saveErrorCaption(_ error: RecipeDraftViewModel.SaveError) -> some View {
        Text(error.localizedDescription)
            .font(AppFont.footnote)
            .foregroundStyle(AppColor.destructive)
            .lineLimit(2)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 20)
            .padding(.top, 6)
            .accessibilityIdentifier(AccessibilityID.Recipes.Builder.saveError)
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
        Self.logger.info("[Recipe] ReviewStep.back tap")
        dismissKeyboard()
        draft.commitCookedOnBlur()
        onBack()
    }

    private func handleSave() {
        Self.logger.info("[Recipe] ReviewStep.save tap")
        dismissKeyboard()
        draft.commitCookedOnBlur()
        onSave()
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
            overlineRow
            heroKcal
                .padding(.top, 7)
            HairlineSeparator()
                .padding(.top, 12)
                .padding(.bottom, 10)
            macroRow
        }
        .padding(.horizontal, 18)
        .padding(.top, 14)
        .padding(.bottom, 15)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(washBackground)
        .glassSurfaceBackground(radius: Radius.recipePreviewCard)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(AccessibilityID.Recipes.Builder.previewCard)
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
        HStack(alignment: .center, spacing: 8) {
            AnimatedCountLabel(
                text: overlineText,
                font: AppFont.eyebrow,
                color: AppColor.textSecondary,
                kerning: 0.55
            )
            Spacer(minLength: 0)
            modeTag
        }
    }

    private var overlineText: String {
        if draft.isFixed {
            return "WHOLE PORTION · \(MacroFormat.grams(draft.rawWeight)) \(dishUnit.uppercased())"
        }
        return "PER 100 \(dishUnit.uppercased())"
    }

    private var modeTag: some View {
        Text(draft.isFixed ? "Fixed" : "Cooked")
            .font(AppFont.caption2.weight(.semibold))
            .kerning(0.2)
            .foregroundStyle(draft.isFixed ? AppColor.textSecondary : AppColor.accentWarn)
            .padding(.horizontal, 8)
            .padding(.vertical, 2)
            .background(
                Capsule()
                    .fill(draft.isFixed ? AppColor.bgTint : AppColor.accentWarn.opacity(0.16))
            )
            .animation(
                AppMotion.ease(duration: AppMotion.Duration.recipeFocusRing),
                value: draft.isFixed
            )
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
        HStack(spacing: 0) {
            macroColumn(label: "Protein", tint: AppColor.accentProtein, value: shownMacros.p)
            Spacer(minLength: 0)
            macroColumn(label: "Fat", tint: AppColor.accentFat, value: shownMacros.f)
            Spacer(minLength: 0)
            macroColumn(label: "Carbs", tint: AppColor.accentCarbs, value: shownMacros.c)
        }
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
                    font: .system(size: 15, weight: .bold, design: .rounded)
                ) { number in
                    String(MacroFormat.grams(number))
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
