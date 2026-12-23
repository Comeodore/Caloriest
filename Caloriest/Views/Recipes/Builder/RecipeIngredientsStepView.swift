import SwiftUI
import UIKit

struct RecipeIngredientsStepView: View {

    let draft: RecipeDraftViewModel
    let onBack: () -> Void
    let onNext: () -> Void
    let onAddIngredient: () -> Void

    @State private var focusedRowId: UUID?
    @State private var scrollRowId: UUID?
    @State private var hint: FormHint?

    var body: some View {
        VStack(spacing: 0) {
            SheetHeader(
                title: String(localized: "Ingredients"),
                leading: .back(onTap: handleBack),
                ctaTitle: String(localized: "Next"),
                ctaProblem: draft.ingredientsProblem?.message,
                topPadding: SheetHeader.recipeTopPadding,
                onCta: handleNext,
                onBlockedCta: handleBlockedNext
            )
            RecipeStepProgress(step: 2)
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        RecipeFieldLabel(draft.name.trimmedNonEmpty ?? String(localized: "New recipe"))
                        ingredientsCard
                        if !draft.rows.isEmpty {
                            runningTotal
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, RecipeStepProgress.gapBelow)
                    .padding(.bottom, 24)
                }
                .onChange(of: scrollRowId) { _, rowId in
                    scroll(to: rowId, with: proxy)
                }
            }
            .swipeToDeleteContainer()
            .scrollBounceBehavior(.basedOnSize)
            .scrollDismissesKeyboard(.interactively)
            .scrollIndicators(.hidden)
            .formBottomBar(isShown: focusedRowId != nil) { KeyboardBar(isTyping: true) }
        }
        .background(KeyboardDismissLayer(backdrop: OnbBackground(), onTap: dismissKeyboard))
        .hintToast($hint, over: .recipeHeader)
        .toolbar(.hidden, for: .navigationBar)
        .onAppear(perform: attendToRow)
        .hintOnProblem(gramsProblem, in: $hint)
        .onChange(of: draft.rows) { _, _ in
            hint = nil
        }
        .overlay(alignment: .bottom) {
            rowUndoOverlay
                .padding(.bottom, 12)
        }
    }

    private var gramsProblem: String? {
        guard focusedRowId == nil else { return nil }
        return draft.rows.first(where: \.isInvalid).map {
            RecipeIngredientsProblem.amountOutOfRange(rowId: $0.rowId, isLiquid: $0.isLiquid).message
        }
    }

    private var listedRows: [RecipeDraftViewModel.Row] {
        var listed = draft.rows
        if let pending = draft.pendingRowDeletion {
            listed.insert(pending.row, at: min(pending.index, listed.count))
        }
        return listed
    }

    private func isDeleted(_ row: RecipeDraftViewModel.Row) -> Bool {
        draft.pendingRowDeletion?.row.rowId == row.rowId
    }

    private var ingredientsCard: some View {
        GlassSurface(radius: Radius.recipeListCard, padding: 0) {
            VStack(spacing: 0) {
                CollapsingRows(items: listedRows, hasContentBelow: true, isDeleted: isDeleted, row: ingredientRow)
                emptyCaption
                    .collapsibleHeight(collapsed: !draft.rows.isEmpty)
                addIngredientRow
            }
            .animation(AppMotion.ease(duration: AppMotion.Duration.rowCollapse), value: draft.rows.map(\.rowId))
        }
    }

    private func ingredientRow(_ row: RecipeDraftViewModel.Row) -> some View {
        RecipeSwipeDeleteRow(
            onDelete: { handleDeleteRow(row) },
            onTap: { focusedRowId = row.rowId },
            isDeleted: isDeleted(row),
            content: { ingredientRowContent(row) }
        )
    }

    private func ingredientRowContent(_ row: RecipeDraftViewModel.Row) -> some View {
        HStack(alignment: .center, spacing: 10) {
            FoodEmojiChip.recipe(imageURL: row.imageURL, emoji: row.emoji, size: 42, radius: Radius.ingredientRowChip)
            IngredientRowTitle(name: row.name, brand: row.brand)
            RecipeGramsChipField(row: row, focusedRowId: $focusedRowId) { text in
                draft.setGrams(rowId: row.rowId, text: text)
            }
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

    private func rowKcal(_ row: RecipeDraftViewModel.Row) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 2) {
            if let kcal = row.kcalForGrams {
                AnimatedNumber(
                    value: kcal,
                    animation: AppMotion.easeOutCubic(duration: AppMotion.Duration.recipeRowKcalTween),
                    font: Font.system(size: 14, weight: .semibold, design: .rounded).monospacedDigit(),
                    color: AppColor.textSecondary
                ) { value in
                    KcalFormat.plain(value)
                }
                Text("kcal")
                    .font(AppFont.kcalUnitSmall)
                    .foregroundStyle(AppColor.textTertiary)
            } else {
                Text("—")
                    .font(.system(size: 14, weight: .semibold, design: .rounded).monospacedDigit())
                    .foregroundStyle(AppColor.textSecondary)
            }
        }
        .fixedSize()
        .frame(minWidth: rowKcalWidth, alignment: .trailing)
    }

    private var rowKcalWidth: CGFloat {
        AppUIFont.recipeRowKcal.width(of: KcalFormat.plain(8888))
            + UIFont.preferredFont(forTextStyle: .caption2).width(of: String(localized: "kcal")) + 2
    }

    private func highlightColor(for row: RecipeDraftViewModel.Row) -> Color {
        draft.highlightedRowId == row.rowId ? AppColor.accentCarbs.opacity(0.14) : .clear
    }

    private var emptyCaption: some View {
        Text("A recipe needs at least one ingredient.")
            .font(.system(size: 13.5))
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
            .frame(maxWidth: .infinity, minHeight: 44)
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
    }

    private var runningTotal: some View {
        Text("\(MacroFormat.grams(draft.rawWeight).formatted()) \(dishUnit) raw · \(KcalFormat.plain(draft.totals.kcal)) kcal total")
            .font(.system(size: 12.5).monospacedDigit())
            .kerning(-0.05)
            .foregroundStyle(AppColor.textTertiary)
            .contentTransition(.numericText(value: draft.totals.kcal))
            .animation(
                AppMotion.ease(duration: AppMotion.Duration.segmentedThumb),
                value: [draft.rawWeight, draft.totals.kcal]
            )
            .frame(maxWidth: .infinity, alignment: .trailing)
            .padding(.horizontal, 4)
            .padding(.top, 8)
    }

    private var rowUndoOverlay: some View {
        UndoToastOverlay(
            id: draft.pendingRowDeletion?.id,
            name: draft.pendingRowDeletion?.row.name ?? "",
            onUndo: draft.undoRowDeletion
        )
    }

    private var dishUnit: String {
        MacroFormat.unitShort(isLiquid: draft.isLiquid)
    }

    private func handleBack() {
        dismissKeyboard()
        onBack()
    }

    private func handleNext() {
        dismissKeyboard()
        onNext()
    }

    private func handleBlockedNext() {
        if let rowId = draft.nextRowToFill(after: focusedRowId) {
            focusRow(rowId)
            return
        }
        guard let rowId = draft.ingredientsProblem?.rowId else { return }
        focusRow(rowId)
    }

    private func attendToRow() {
        guard let attention = draft.takeAttention() else { return }
        hint = attention.alreadyAddedName.map { .note(String(localized: "“\($0)” is already in the recipe")) }
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(AppMotion.Duration.pushSettle))
            focusRow(attention.rowId)
        }
    }

    private func focusRow(_ rowId: UUID) {
        guard draft.rows.contains(where: { $0.rowId == rowId }) else { return }
        focusedRowId = rowId
        scrollRowId = rowId
    }

    private func scroll(to rowId: UUID?, with proxy: ScrollViewProxy) {
        guard let rowId else { return }
        withAnimation(AppMotion.standard(duration: AppMotion.Duration.recipeRowInsert)) {
            proxy.scrollTo(rowId, anchor: .center)
        }
        scrollRowId = nil
    }

    private func handleAddIngredient() {
        dismissKeyboard()
        onAddIngredient()
    }

    private func handleDeleteRow(_ row: RecipeDraftViewModel.Row) {
        if focusedRowId == row.rowId {
            focusedRowId = nil
        }
        withAnimation(AppMotion.ease(duration: AppMotion.Duration.rowCollapse)) {
            draft.deleteRow(rowId: row.rowId)
        }
    }

    private func dismissKeyboard() {
        focusedRowId = nil
        Keyboard.dismiss()
    }
}

private struct RecipeGramsChipField: View {

    let row: RecipeDraftViewModel.Row
    @Binding var focusedRowId: UUID?
    let onGramsChange: (String) -> Void

    var body: some View {
        NumericChipField(
            text: gramsBinding,
            isFocused: focusBinding,
            limit: .ingredient(isLiquid: row.isLiquid),
            font: AppUIFont.gramsChip,
            unit: unit,
            unitFont: AppUIFont.rounded(size: 13, weight: .semibold),
            isInvalid: row.isInvalid,
            selectsTextOnFocus: true,
            cornerRadius: Radius.recipeGramsChip,
            horizontalPadding: 8,
            verticalPadding: 3,
            unitColor: unitColor
        )
    }

    private var gramsBinding: Binding<String> {
        Binding(
            get: { row.gramsText },
            set: { onGramsChange($0) }
        )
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
        !row.gramsText.isEmpty
    }

    private var unitColor: Color {
        hasValue && !row.isInvalid ? AppColor.textSecondary : AppColor.textTertiary
    }

    private var unit: String {
        MacroFormat.unitShort(isLiquid: row.isLiquid)
    }
}
