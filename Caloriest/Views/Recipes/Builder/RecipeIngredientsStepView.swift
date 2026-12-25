import SwiftUI
import UIKit

struct RecipeIngredientsStepView: View {

    private struct ScrollTarget: Equatable {
        let rowId: UUID
        let isAnimated: Bool
    }

    let draft: RecipeDraftViewModel
    let onBack: () -> Void
    let onNext: () -> Void
    let onAddIngredient: () -> Void

    @State private var focusedRowId: UUID?
    @State private var attendedRowId: UUID?
    @State private var scrollTarget: ScrollTarget?
    @State private var hint: FormHint?

    var body: some View {
        VStack(spacing: 0) {
            SheetHeader(
                title: String(localized: "Ingredients"),
                leading: .back(onTap: handleBack)
            )
            RecipeStepProgress(step: 2)
            ZStack(alignment: .top) {
                if draft.rows.isEmpty {
                    emptyState
                        .transition(.opacity)
                } else {
                    filledState
                        .transition(.opacity)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .formBottomBar {
                KeyboardBar(isTyping: focusedRowId != nil) { mainButton }
                    .overlay(alignment: .top) {
                        rowUndoOverlay
                            .padding(.horizontal, -16)
                            .alignmentGuide(.top) { $0[.bottom] + 14 }
                    }
            }
        }
        .background(KeyboardDismissLayer(backdrop: OnbBackground(), onTap: dismissKeyboard))
        .hintToast($hint)
        .toolbar(.hidden, for: .navigationBar)
        .onAppear(perform: attendToRow)
        .focusAfterPush(everyTime: true, focusAttendedRow)
        .hintOnProblem(gramsProblem, in: $hint)
        .onChange(of: draft.rows) { _, _ in
            hint = nil
        }
    }

    private var emptyState: some View {
        ContentUnavailableView(
            "No ingredients yet",
            systemImage: "carrot",
            description: Text("Add what goes into the recipe, then enter how much of each.")
        )
    }

    private var filledState: some View {
        VStack(spacing: 0) {
            runningTotal
            ScrollViewReader { proxy in
                ScrollView {
                    ingredientsCard
                        .padding(.horizontal, 16)
                        .padding(.top, EdgeFade.underHeader)
                        .padding(.bottom, 24)
                }
                .onChange(of: scrollTarget, initial: true) { _, target in
                    scroll(to: target, with: proxy)
                }
            }
            .scrollBounceBehavior(.basedOnSize)
            .scrollDismissesKeyboard(.interactively)
            .scrollIndicators(.hidden)
            .edgeFade(top: EdgeFade.underHeader)
        }
    }

    private var mainButton: some View {
        let isEmpty = draft.rows.isEmpty
        return FormMainButton(
            title: isEmpty ? String(localized: "Add ingredients") : String(localized: "Next"),
            systemImage: isEmpty ? "plus" : nil,
            problem: isEmpty ? nil : draft.ingredientsProblem?.message,
            onBlocked: handleBlockedNext,
            onTap: { isEmpty ? handleAddIngredient() : handleNext() }
        )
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
        GlassSurface(radius: Radius.card, padding: 0) {
            VStack(spacing: 0) {
                CollapsingRows(items: listedRows, hasContentBelow: true, isDeleted: isDeleted, row: ingredientRow)
                addIngredientRow
            }
        }
    }

    private func ingredientRow(_ row: RecipeDraftViewModel.Row) -> some View {
        RecipeSwipeDeleteRow(
            onDelete: { handleDeleteRow(row) },
            onTap: { focusedRowId = row.rowId },
            content: { ingredientRowContent(row) }
        )
    }

    private func ingredientRowContent(_ row: RecipeDraftViewModel.Row) -> some View {
        HStack(alignment: .center, spacing: 10) {
            FoodEmojiChip(imageURL: row.imageURL, emoji: row.emoji)
            IngredientRowTitle(name: row.name, brand: row.brand, amount: kcalText(row))
            RecipeGramsChipField(row: row, focusedRowId: $focusedRowId) { text in
                draft.setGrams(rowId: row.rowId, text: text)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(highlightColor(for: row))
        .animation(
            AppMotion.ease(duration: AppMotion.Duration.recipeHighlightFade),
            value: draft.highlightedRowId
        )
        .contentShape(Rectangle())
    }

    private func kcalText(_ row: RecipeDraftViewModel.Row) -> String {
        guard let kcal = row.kcalForGrams else {
            return Quantity.kcalPer100(row.per100g.kcal, isLiquid: row.isLiquid)
        }
        return Quantity.kcal(kcal)
    }

    private func highlightColor(for row: RecipeDraftViewModel.Row) -> Color {
        draft.highlightedRowId == row.rowId ? AppColor.accentCarbs.opacity(0.14) : .clear
    }

    private var addIngredientRow: some View {
        Button(action: handleAddIngredient) {
            HStack(spacing: 10) {
                Image(systemName: "plus.circle.fill")
                    .font(.system(size: 25, weight: .medium))
                    .frame(width: 48)
                Text("Add ingredients")
                    .font(AppFont.rowTitle)
                    .kerning(-0.24)
                Spacer(minLength: 0)
            }
            .foregroundStyle(AppColor.textLink)
            .padding(.horizontal, 12)
            .frame(minHeight: 56)
            .contentShape(Rectangle())
        }
        .buttonStyle(.rowHighlight)
    }

    private var runningTotal: some View {
        HStack(alignment: .firstTextBaseline, spacing: 5) {
            AnimatedNumber(
                value: draft.totals.kcal,
                animation: AppMotion.easeOutCubic(duration: AppMotion.Duration.recipeRowKcalTween),
                font: AppFont.paceBig
            ) { KcalFormat.plain($0) }
            Text("kcal")
                .font(AppFont.subhead)
                .foregroundStyle(AppColor.textSecondary)
            Spacer(minLength: 8)
            Text("\(Quantity.amount(draft.rawWeight.rounded(), isLiquid: draft.isLiquid)) before cooking")
                .font(AppFont.subhead.monospacedDigit())
                .foregroundStyle(AppColor.textSecondary)
                .lineLimit(1)
        }
        .padding(.horizontal, 20)
        .padding(.top, 8)
    }

    private var rowUndoOverlay: some View {
        UndoToastOverlay(
            id: draft.pendingRowDeletion?.id,
            name: draft.pendingRowDeletion?.row.name ?? "",
            onUndo: draft.undoRowDeletion
        )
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
        hint = attention.alreadyAddedName.map { _ in .alreadyInRecipe }
        scrollTarget = ScrollTarget(rowId: attention.rowId, isAnimated: false)
        attendedRowId = attention.rowId
    }

    private func focusAttendedRow() {
        guard let rowId = attendedRowId else { return }
        attendedRowId = nil
        guard draft.rows.contains(where: { $0.rowId == rowId }) else { return }
        focusedRowId = rowId
    }

    private func focusRow(_ rowId: UUID) {
        guard draft.rows.contains(where: { $0.rowId == rowId }) else { return }
        focusedRowId = rowId
        scrollTarget = ScrollTarget(rowId: rowId, isAnimated: true)
    }

    private func scroll(to target: ScrollTarget?, with proxy: ScrollViewProxy) {
        guard let target else { return }
        let animation = target.isAnimated ? AppMotion.standard(duration: AppMotion.Duration.recipeRowInsert) : nil
        withAnimation(animation) {
            proxy.scrollTo(target.rowId, anchor: UnitPoint(x: 0.5, y: 0.3))
        }
        scrollTarget = nil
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
            font: AppUIFont.amountField,
            unit: unit,
            unitFont: UIFont.systemFont(ofSize: 15),
            isInvalid: row.isInvalid,
            selectsTextOnFocus: true,
            cornerRadius: Radius.input,
            horizontalPadding: 10,
            verticalPadding: 10,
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
