import SwiftUI
import UIKit

struct RecipeIngredientsStepView: View {

    private static let focusAfterPopMs = 420

    let draft: RecipeDraftViewModel
    let onBack: () -> Void
    let onNext: () -> Void
    let onAddIngredient: () -> Void

    @State private var focusedRowId: UUID?
    @State private var rowHeights: [UUID: CGFloat] = [:]
    @State private var emptyCaptionHeight: CGFloat = 0
    @State private var scrollRowId: UUID?
    @State private var hint: FormHint?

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
            SheetHeader(
                title: String(localized: "Ingredients"),
                leading: .back(onTap: handleBack),
                ctaTitle: String(localized: "Next"),
                ctaEnabled: draft.canProceedFromIngredients,
                animatesCtaColor: true,
                topPadding: 6,
                onCta: handleNext,
                onBlockedCta: handleBlockedNext
            )
            RecipeStepProgress(step: 2)
            FormHintLine(hint: hint)
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: 0) {
                        RecipeFieldLabel(draft.name.trimmedNonEmpty ?? String(localized: "New recipe"))
                        ingredientsCard
                        if focusedRowId == nil, draft.rows.contains(where: \.isInvalid) {
                            gramsRangeCaption
                        }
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
            .scrollBounceBehavior(.basedOnSize)
            .scrollDismissesKeyboard(.interactively)
            .scrollIndicators(.hidden)
            .safeAreaInset(edge: .bottom) {
                KeyboardDismissButton(visible: focusedRowId != nil, onTap: dismissKeyboard)
            }
        }
        .movesWithHint(hint)
        .background(tapOutsideDismissLayer)
        .toolbar(.hidden, for: .navigationBar)
        .onAppear(perform: attendToRow)
        .onChange(of: draft.rows) { _, _ in
            hint = nil
        }
        .overlay(alignment: .bottom) {
            rowUndoOverlay
                .padding(.bottom, 12)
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

    private var gramsRangeCaption: some View {
        Text("One ingredient can weigh from \(RecipeMath.gramsRange.lowerBound.formatted()) to \(RecipeMath.gramsRange.upperBound.formatted()) g.")
            .font(AppFont.footnote)
            .foregroundStyle(AppColor.destructive)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 16)
            .padding(.top, 8)
    }

    private var rowTransition: AnyTransition {
        .asymmetric(
            insertion: .offset(y: 6).combined(with: .opacity),
            removal: .opacity
        )
    }

    private func ingredientRow(_ display: DisplayRow) -> some View {
        RecipeSwipeDeleteRow(
            onDelete: { handleDeleteRow(display.row) },
            onTap: { focusedRowId = display.row.rowId },
            content: {
                ingredientRowContent(display.row)
            }
        )
        .hairlineBelow(!display.collapsed)
        .collapsibleHeight(
            collapsed: display.collapsed,
            measuredNaturalHeight: rowHeights[display.id] ?? 0
        ) { height in
            rowHeights[display.id] = height
        }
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
        let number = ("888" as NSString).size(withAttributes: [.font: AppUIFont.recipeRowKcal]).width
        let unit = (String(localized: "kcal") as NSString).size(withAttributes: [.font: UIFont.preferredFont(forTextStyle: .caption2)]).width
        return ceil(number + unit) + 2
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
        HStack(spacing: 4) {
            AnimatedNumber(
                value: draft.rawWeight,
                animation: AppMotion.easeOutCubic(duration: AppMotion.Duration.recipeRowKcalTween),
                font: Font.system(size: 12.5),
                color: AppColor.textTertiary
            ) { value in
                MacroFormat.grams(value).formatted()
            }
            Text("\(dishUnit) raw ·")
            AnimatedNumber(
                value: draft.totals.kcal,
                animation: AppMotion.easeOutCubic(duration: AppMotion.Duration.recipeRowKcalTween),
                font: Font.system(size: 12.5),
                color: AppColor.textTertiary
            ) { value in
                KcalFormat.plain(value)
            }
            Text("kcal total")
        }
        .font(.system(size: 12.5).monospacedDigit())
        .kerning(-0.05)
        .foregroundStyle(AppColor.textTertiary)
        .frame(maxWidth: .infinity, alignment: .trailing)
        .padding(.horizontal, 4)
        .padding(.top, 8)
    }

    private var rowUndoOverlay: some View {
        ZStack {
            if let pending = draft.pendingRowDeletion {
                UndoToastPlate(
                    message: String(localized: "Deleted “\(pending.row.name)”"),
                    onUndo: handleUndoRowDeletion
                )
                .id(pending.id)
                .transition(
                    .offset(y: 20)
                        .combined(with: .scale(scale: 0.97))
                        .combined(with: .opacity)
                )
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
        guard let problem = draft.ingredientsProblem else { return }
        hint = .problem(problem.message)
        guard let rowId = problem.rowId else { return }
        focusRow(rowId)
    }

    private func attendToRow() {
        guard let attention = draft.takeAttention() else { return }
        hint = attention.alreadyAddedName.map { .note(String(localized: "“\($0)” is already in the recipe")) }
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(Self.focusAfterPopMs))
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

    private func handleUndoRowDeletion() {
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
    let onGramsChange: (String) -> Void

    var body: some View {
        NumericChipField(
            text: gramsBinding,
            isFocused: focusBinding,
            maxIntDigits: RecipeDraftViewModel.maxGramsDigits,
            restingIntDigits: 4,
            precision: 1,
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
