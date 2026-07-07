import CaloriestShared
import OSLog
import SwiftUI
import UIKit

struct RecipeIngredientsStepView: View {

    private static let logger: Logger = .caloriest(.recipe)

    let draft: RecipeDraftViewModel
    let onBack: () -> Void
    let onNext: () -> Void
    let onAddIngredient: () -> Void

    @State private var focusedRowId: UUID?
    @State private var rowHeights: [UUID: CGFloat] = [:]
    @State private var emptyCaptionHeight: CGFloat = 0

    private struct DisplayRow: Identifiable {

        let row: RecipeDraftViewModel.Row
        let collapsed: Bool
        let visibleIndex: Int?

        var id: UUID {
            row.rowId
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            RecipeEditorHeader(
                title: "Ingredients",
                leading: .back(onTap: handleBack),
                ctaTitle: "Next",
                ctaIdentifier: AccessibilityID.Recipes.Builder.ingredientsNextButton,
                ctaEnabled: draft.canProceedFromIngredients,
                onCta: handleNext
            )
            RecipeStepProgress(step: 2)
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    RecipeFieldLabel("Ingredients · \(draft.name.trimmedNonEmpty ?? "New recipe")")
                    ingredientsCard
                    if !draft.rows.isEmpty {
                        runningTotal
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 24)
            }
            .scrollBounceBehavior(.basedOnSize)
            .scrollDismissesKeyboard(.interactively)
            .scrollIndicators(.hidden)
            .safeAreaInset(edge: .bottom) {
                KeyboardDismissButton(visible: focusedRowId != nil, onTap: dismissKeyboard)
            }
        }
        .background(tapOutsideDismissLayer)
        .toolbar(.hidden, for: .navigationBar)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(AccessibilityID.Recipes.Builder.ingredientsStep)
        .overlay(alignment: .bottom) {
            rowUndoOverlay
                .padding(.bottom, 12)
        }
        .onAppear {
            Self.logger.info("[Recipe] IngredientsStep.appear rows=\(draft.rows.count, privacy: .public)")
        }
        .onDisappear {
            Self.logger.info("[Recipe] IngredientsStep.disappear")
        }
    }

    private var displayRows: [DisplayRow] {
        var raw: [(row: RecipeDraftViewModel.Row, collapsed: Bool)] = draft.rows.map { ($0, false) }
        if let pending = draft.pendingRowDeletion {
            raw.insert((pending.row, true), at: min(pending.index, raw.count))
        }
        var visibleCursor = 0
        return raw.map { row, collapsed in
            let index: Int? = collapsed ? nil : visibleCursor
            if !collapsed { visibleCursor += 1 }
            return DisplayRow(row: row, collapsed: collapsed, visibleIndex: index)
        }
    }

    private var ingredientsCard: some View {
        GlassSurface(radius: Radius.recipeListCard, padding: 0) {
            VStack(spacing: 0) {
                ForEach(displayRows) { display in
                    ingredientRow(display)
                        .transition(rowTransition)
                }
                emptyCaption
                    .accessibilityHidden(!draft.rows.isEmpty)
                    .collapsibleHeight(
                        collapsed: !draft.rows.isEmpty,
                        measuredNaturalHeight: emptyCaptionHeight
                    ) { height in
                        emptyCaptionHeight = height
                    }
                addIngredientRow
            }
            .animation(
                AppMotion.standard(duration: AppMotion.Duration.recipeRowInsert),
                value: draft.rows.map(\.rowId)
            )
        }
    }

    private var rowTransition: AnyTransition {
        .asymmetric(
            insertion: .offset(y: 6).combined(with: .opacity),
            removal: .opacity
        )
    }

    private func ingredientRow(_ display: DisplayRow) -> some View {
        RecipeSwipeDeleteRow(
            deleteLabel: "Delete \(display.row.name)",
            onDelete: { handleDeleteRow(display.row) },
            content: {
                ingredientRowContent(display.row)
            }
        )
        .hairlineBelow(!display.collapsed)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(rowIdentifier(display))
        .accessibilityHidden(display.collapsed)
        .collapsibleHeight(
            collapsed: display.collapsed,
            measuredNaturalHeight: rowHeights[display.id] ?? 0
        ) { height in
            rowHeights[display.id] = height
        }
    }

    private func rowIdentifier(_ display: DisplayRow) -> String {
        guard let index = display.visibleIndex else {
            return AccessibilityID.Recipes.Builder.ingredientRowID(at: -1)
        }
        return AccessibilityID.Recipes.Builder.ingredientRowID(at: index)
    }

    private func ingredientRowContent(_ row: RecipeDraftViewModel.Row) -> some View {
        HStack(alignment: .center, spacing: 10) {
            RecipeEmojiChip(imageURL: row.imageURL, emoji: row.emoji, size: 42, radius: Radius.ingredientRowChip)
            VStack(alignment: .leading, spacing: 1) {
                Text(row.name)
                    .font(.system(size: 15, weight: .medium))
                    .kerning(-0.24)
                    .foregroundStyle(AppColor.textPrimary)
                    .lineLimit(1)
                    .truncationMode(.tail)
                if let brand = row.brand?.trimmedNonEmpty {
                    Text(brand)
                        .font(.system(size: 11.5, weight: .regular))
                        .kerning(-0.05)
                        .foregroundStyle(AppColor.textTertiary)
                        .lineLimit(1)
                        .truncationMode(.tail)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            RecipeGramsChipField(row: row, focusedRowId: $focusedRowId) { text in
                draft.setGrams(rowId: row.rowId, text: text)
            }
            rowKcalSeparator
            rowKcal(row)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(highlightColor(for: row))
        .animation(
            AppMotion.ease(duration: AppMotion.Duration.recipeHighlightFade),
            value: draft.highlightedRowId
        )
        .contentShape(Rectangle())
    }

    private var rowKcalSeparator: some View {
        Rectangle()
            .fill(AppColor.separator)
            .frame(width: 0.5, height: 20)
    }

    private func rowKcal(_ row: RecipeDraftViewModel.Row) -> some View {
        Group {
            if let kcal = row.kcalForGrams {
                AnimatedNumber(
                    value: kcal,
                    animation: AppMotion.easeOutCubic(duration: AppMotion.Duration.recipeRowKcalTween),
                    font: .system(size: 14, weight: .semibold, design: .rounded).monospacedDigit(),
                    color: AppColor.textSecondary
                ) { value in
                    KcalFormat.plain(value)
                }
            } else {
                Text("—")
                    .font(.system(size: 14, weight: .semibold, design: .rounded).monospacedDigit())
                    .foregroundStyle(AppColor.textSecondary)
            }
        }
        .frame(width: rowKcalWidth, alignment: .trailing)
    }

    private var rowKcalWidth: CGFloat {
        let measured = ("8888" as NSString)
            .size(withAttributes: [.font: AppUIFont.recipeRowKcal])
            .width
        return ceil(measured)
    }

    private func highlightColor(for row: RecipeDraftViewModel.Row) -> Color {
        draft.highlightedRowId == row.rowId ? AppColor.accentCarbs.opacity(0.14) : .clear
    }

    private var emptyCaption: some View {
        Text("A recipe needs at least one ingredient.")
            .font(.system(size: 13.5, weight: .regular))
            .kerning(-0.08)
            .foregroundStyle(AppColor.textTertiary)
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 14)
            .padding(.top, 16)
            .padding(.bottom, 4)
    }

    private var addIngredientRow: some View {
        Button(action: handleAddIngredient) {
            HStack(spacing: 7) {
                Image(systemName: "plus")
                    .font(.system(size: 16, weight: .medium))
                    .foregroundStyle(AppColor.accentSystem)
                Text("Add ingredient")
                    .font(AppFont.rowTitle)
                    .kerning(-0.24)
                    .foregroundStyle(AppColor.accentSystem)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 9)
            .overlay(
                RoundedRectangle(cornerRadius: Radius.recipeDashedAdd, style: .continuous)
                    .strokeBorder(
                        AppColor.accentSystem.opacity(0.45),
                        style: StrokeStyle(lineWidth: 1.4, dash: [5, 5])
                    )
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .accessibilityLabel("Add ingredient")
        .accessibilityIdentifier(AccessibilityID.Recipes.Builder.addIngredientRow)
    }

    private var runningTotal: some View {
        HStack(spacing: 4) {
            AnimatedNumber(
                value: draft.rawWeight,
                animation: AppMotion.easeOutCubic(duration: AppMotion.Duration.recipeRowKcalTween),
                font: .system(size: 12.5, weight: .regular),
                color: AppColor.textTertiary
            ) { value in
                String(MacroFormat.grams(value))
            }
            Text("\(dishUnit) raw ·")
            AnimatedNumber(
                value: draft.totals.kcal,
                animation: AppMotion.easeOutCubic(duration: AppMotion.Duration.recipeRowKcalTween),
                font: .system(size: 12.5, weight: .regular),
                color: AppColor.textTertiary
            ) { value in
                KcalFormat.plain(value)
            }
            Text("kcal total")
        }
        .font(.system(size: 12.5, weight: .regular).monospacedDigit())
        .kerning(-0.05)
        .foregroundStyle(AppColor.textTertiary)
        .frame(maxWidth: .infinity, alignment: .trailing)
        .padding(.horizontal, 4)
        .padding(.top, 8)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier(AccessibilityID.Recipes.Builder.runningTotal)
    }

    private var rowUndoOverlay: some View {
        ZStack {
            if let pending = draft.pendingRowDeletion {
                UndoToastPlate(
                    message: "Removed «\(pending.row.name)»",
                    undoIdentifier: AccessibilityID.Recipes.Builder.rowUndoButton,
                    onUndo: handleUndoRowDeletion
                )
                .id(pending.id)
                .transition(
                    .offset(y: 20)
                        .combined(with: .scale(scale: 0.97))
                        .combined(with: .opacity)
                )
                .accessibilityElement(children: .contain)
                .accessibilityIdentifier(AccessibilityID.Recipes.Builder.rowUndoToast)
            }
        }
        .frame(maxWidth: .infinity)
        .animation(
            AppMotion.standard(duration: AppMotion.Duration.undoPlateIn),
            value: draft.pendingRowDeletion?.id
        )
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
        Self.logger.info("[Recipe] IngredientsStep.back tap")
        dismissKeyboard()
        onBack()
    }

    private func handleNext() {
        Self.logger.info("[Recipe] IngredientsStep.next tap rows=\(draft.rows.count, privacy: .public)")
        dismissKeyboard()
        onNext()
    }

    private func handleAddIngredient() {
        Self.logger.info("[Recipe] IngredientsStep.addIngredient tap")
        dismissKeyboard()
        onAddIngredient()
    }

    private func handleDeleteRow(_ row: RecipeDraftViewModel.Row) {
        Self.logger.info("[Recipe] IngredientsStep.deleteRow name=\(row.name, privacy: .public)")
        if focusedRowId == row.rowId {
            focusedRowId = nil
        }
        withAnimation(AppMotion.ease(duration: AppMotion.Duration.rowCollapse)) {
            draft.deleteRow(rowId: row.rowId)
        }
    }

    private func handleUndoRowDeletion() {
        Self.logger.info("[Recipe] IngredientsStep.undoRow tap")
        withAnimation(AppMotion.ease(duration: AppMotion.Duration.rowCollapse)) {
            draft.undoRowDeletion()
        }
    }

    private func dismissKeyboard() {
        focusedRowId = nil
        UIApplication.shared.sendAction(
            #selector(UIResponder.resignFirstResponder),
            to: nil,
            from: nil,
            for: nil
        )
    }
}

private struct RecipeGramsChipField: View {

    let row: RecipeDraftViewModel.Row
    @Binding var focusedRowId: UUID?
    let onChange: (String) -> Void

    @State private var text: String

    init(
        row: RecipeDraftViewModel.Row,
        focusedRowId: Binding<UUID?>,
        onChange: @escaping (String) -> Void
    ) {
        self.row = row
        _focusedRowId = focusedRowId
        self.onChange = onChange
        _text = State(initialValue: row.gramsText)
    }

    var body: some View {
        HStack(alignment: .center, spacing: 5) {
            chip
            Text(unit)
                .font(.system(size: 13, weight: .semibold, design: .rounded))
                .foregroundStyle(unitColor)
                .frame(width: unitWidth, alignment: .leading)
        }
    }

    private var chip: some View {
        NumericTextField(
            text: $text,
            isFocused: focusBinding,
            maxIntDigits: RecipeDraftViewModel.maxGramsDigits,
            precision: 1,
            font: AppUIFont.gramsChip,
            textColor: UIColor(valueColor),
            tintColor: UIColor(AppColor.accentSystem),
            width: fieldWidth,
            placeholder: "0",
            accessibilityIdentifier: AccessibilityID.Recipes.Builder.gramsFieldID(rowId: row.rowId),
            accessibilityLabel: "\(row.name) amount"
        ) { onChange($0) }
            .frame(width: fieldWidth)
            .onChange(of: row.gramsText) { _, newValue in
                if newValue != text {
                    text = newValue
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(
                RoundedRectangle(cornerRadius: Radius.recipeGramsChip, style: .continuous)
                    .fill(AppColor.bgTint)
            )
            .overlay(
                RoundedRectangle(cornerRadius: Radius.recipeGramsChip, style: .continuous)
                    .strokeBorder(ringColor, lineWidth: 1.5)
            )
            .contentShape(Rectangle())
            .onTapGesture {
                focusedRowId = row.rowId
            }
            .animation(AppMotion.ease(duration: AppMotion.Duration.recipeFocusRing), value: isFocused)
            .animation(AppMotion.ease(duration: AppMotion.Duration.recipeFocusRing), value: row.isInvalid)
    }

    private var isFocused: Bool {
        focusedRowId == row.rowId
    }

    private var focusBinding: Binding<Bool> {
        Binding(
            get: { focusedRowId == row.rowId },
            set: {
                if $0 {
                    focusedRowId = row.rowId
                } else if focusedRowId == row.rowId {
                    focusedRowId = nil
                }
            }
        )
    }

    private var hasValue: Bool {
        !text.isEmpty
    }

    private var valueColor: Color {
        row.isInvalid ? AppColor.destructive : AppColor.textPrimary
    }

    private var unitColor: Color {
        hasValue && !row.isInvalid ? AppColor.textSecondary : AppColor.textTertiary
    }

    private var ringColor: Color {
        if isFocused { return AppColor.accentSystem }
        if row.isInvalid { return AppColor.destructive }
        return .clear
    }

    private var unit: String {
        MacroFormat.unitShort(isLiquid: row.isLiquid)
    }

    private var fieldWidth: CGFloat {
        let placeholder = String(repeating: "8", count: RecipeDraftViewModel.maxGramsDigits) + ".8"
        let measured = (placeholder as NSString)
            .size(withAttributes: [.font: AppUIFont.gramsChip])
            .width
        return ceil(measured) + 2
    }

    private var unitWidth: CGFloat {
        let unitFont = AppUIFont.rounded(size: 13, weight: .semibold)
        let widest = ["ml", "g"]
            .map { ($0 as NSString).size(withAttributes: [.font: unitFont]).width }
            .max() ?? 0
        return ceil(widest)
    }
}
