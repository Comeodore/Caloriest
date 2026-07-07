import CaloriestShared
import OSLog
import SwiftUI
import UIKit

struct IngredientSelectionView: View {

    private static let logger: Logger = .caloriest(.recipe)

    let draft: RecipeDraftViewModel
    let history: [Ingredient]
    let sessionFound: [Ingredient]
    let filterResetToken: Int
    let onBack: () -> Void
    let onAdd: ([Ingredient]) -> Void
    let onFindNew: (String) -> Void
    let onScan: () -> Void

    @State private var vm = IngredientSelectionViewModel()
    @State private var frozenExclusionRows: [RecipeDraftViewModel.Row]?
    @FocusState private var filterFocused: Bool

    var body: some View {
        VStack(spacing: 0) {
            RecipeEditorHeader(
                title: "Add ingredients",
                leading: .back(onTap: handleBack),
                ctaTitle: "Add",
                ctaIdentifier: AccessibilityID.Recipes.Selection.addButton,
                ctaEnabled: vm.hasSelection,
                onCta: handleAdd
            )
            findNewRow
                .padding(.horizontal, 16)
                .padding(.top, 8)
            filterField
                .padding(.horizontal, 16)
                .padding(.top, 10)
            bodyRegion
        }
        .safeAreaInset(edge: .bottom) {
            KeyboardDismissButton(visible: filterFocused, onTap: dismissKeyboard)
        }
        .background(OnbBackground().ignoresSafeArea())
        .onChange(of: sessionFound) { _, _ in
            ingestSessionFound(proxy: nil)
        }
        .onChange(of: filterResetToken) { _, _ in
            handleFilterReset()
        }
        .toolbar(.hidden, for: .navigationBar)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(AccessibilityID.Recipes.Selection.view)
        .onAppear {
            frozenExclusionRows = draft.rows
            ingestSessionFound(proxy: nil)
            Self.logger
                .info(
                    "[Recipe] IngredientSelection.appear history=\(history.count, privacy: .public) draftRows=\(draft.rows.count, privacy: .public) found=\(sessionFound.count, privacy: .public)"
                )
        }
        .onDisappear {
            Self.logger.info("[Recipe] IngredientSelection.disappear")
        }
    }

    private func ingestSessionFound(proxy: ScrollViewProxy?) {
        for ingredient in sessionFound where !vm.isSessionKnown(ingredient) {
            vm.ingestFound(ingredient, history: history, draftRows: exclusionRows)
        }
        vm.markSessionSeen(sessionFound)
        guard let proxy, let key = vm.consumeLastFoundKey() else { return }
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(120))
            withAnimation(AppMotion.ease(duration: AppMotion.Duration.recipeFocusRing)) {
                proxy.scrollTo(key, anchor: .center)
            }
        }
    }

    private var exclusionRows: [RecipeDraftViewModel.Row] {
        frozenExclusionRows ?? draft.rows
    }

    private var availableIngredients: [Ingredient] {
        vm.available(history: history, draftRows: exclusionRows)
    }

    private var filteredIngredients: [Ingredient] {
        vm.filtered(history: history, draftRows: exclusionRows)
    }

    private var findNewRow: some View {
        Button(action: handleFindNew) {
            HStack(spacing: 11) {
                RoundedRectangle(cornerRadius: Radius.recipeIconBadge, style: .continuous)
                    .fill(AppColor.accentSystem.opacity(0.16))
                    .frame(width: 32, height: 32)
                    .overlay(
                        Image(systemName: "plus.magnifyingglass")
                            .font(.system(size: 18, weight: .medium))
                            .foregroundStyle(AppColor.accentSystem)
                    )
                VStack(alignment: .leading, spacing: 1) {
                    Text("Search online")
                        .font(AppFont.rowTitle)
                        .kerning(-0.24)
                        .foregroundStyle(AppColor.textPrimary)
                    Text("Online results and Gemini suggestion")
                        .font(.system(size: 11.5, weight: .regular))
                        .kerning(-0.05)
                        .foregroundStyle(AppColor.textTertiary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "chevron.right")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(AppColor.textTertiary)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 11)
            .contentShape(Rectangle())
        }
        .buttonStyle(FindNewRowPressStyle())
        .accessibilityLabel("Search online")
        .accessibilityIdentifier(AccessibilityID.Recipes.Selection.findNewRow)
    }

    private var filterField: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 18, weight: .medium))
                .foregroundStyle(AppColor.textSecondary)
            TextField("Filter your ingredients", text: $vm.query)
                .font(AppFont.body)
                .kerning(-0.43)
                .foregroundStyle(AppColor.textPrimary)
                .focused($filterFocused)
                .submitLabel(.done)
                .accessibilityLabel("Filter your ingredients")
                .accessibilityIdentifier(AccessibilityID.Recipes.Selection.filterField)
            if !vm.query.isEmpty {
                Button {
                    handleClearFilter()
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 17))
                        .foregroundStyle(AppColor.textTertiary)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Clear filter")
                .accessibilityIdentifier(AccessibilityID.Recipes.Selection.filterClearButton)
            }
        }
        .padding(.horizontal, 11)
        .frame(height: 40)
        .background(
            RoundedRectangle(cornerRadius: Radius.searchRow, style: .continuous)
                .fill(AppColor.bgTint)
        )
    }

    private var bodyRegion: some View {
        ZStack(alignment: .top) {
            if availableIngredients.isEmpty {
                emptyStateView
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                    .padding(.horizontal, 16)
                    .transition(.opacity)
            } else if filteredIngredients.isEmpty {
                noMatchStateView
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                    .padding(.horizontal, 16)
                    .transition(.opacity)
            } else {
                ScrollViewReader { proxy in
                    ScrollView {
                        listContent
                    }
                    .scrollBounceBehavior(.basedOnSize)
                    .scrollDismissesKeyboard(.interactively)
                    .scrollIndicators(.hidden)
                    .onChange(of: sessionFound) { _, _ in
                        ingestSessionFound(proxy: proxy)
                    }
                }
                .transition(.opacity)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .animation(AppMotion.ease(duration: AppMotion.Duration.recipeFocusRing), value: availableIngredients.isEmpty)
        .animation(AppMotion.ease(duration: AppMotion.Duration.recipeFocusRing), value: filteredIngredients.isEmpty)
    }

    private var listContent: some View {
        VStack(alignment: .leading, spacing: 0) {
            RecipeFieldLabel("Your recent ingredients")
            GlassSurface(radius: Radius.recipeListCard, padding: 0) {
                VStack(spacing: 0) {
                    ForEach(Array(filteredIngredients.enumerated()), id: \.element.selectionKey) { index, ingredient in
                        selectionRow(ingredient, index: index)
                            .id(ingredient.selectionKey)
                            .hairlineBelow(index < filteredIngredients.count - 1)
                    }
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 12)
        .padding(.bottom, 24)
    }

    private var emptyStateView: some View {
        AddEmptyStateView(
            title: history.isEmpty ? "Nothing here yet" : "All your ingredients are in this recipe",
            message: history.isEmpty
                ? "Search online for your first ingredient — it lands in your history for next time."
                : "Search online for a new one to keep building.",
            topAnchored: true
        ) {
            findActionChip
            scanActionChip
        }
        .accessibilityIdentifier(AccessibilityID.Recipes.Selection.emptyState)
    }

    private var noMatchStateView: some View {
        AddEmptyStateView(
            title: "No matches for “\(vm.query.trimmed)”",
            message: "Try different words, or search online.",
            topAnchored: true
        ) {
            findActionChip
            scanActionChip
        }
        .accessibilityIdentifier(AccessibilityID.Recipes.Selection.emptyState)
    }

    private var findActionChip: some View {
        ActionChip(label: "Search online", tint: AppColor.accentSystem, onTap: handleFindNew) {
            Image(systemName: "plus.magnifyingglass")
                .font(.system(size: 18, weight: .medium))
                .foregroundStyle(AppColor.accentSystem)
        }
        .accessibilityIdentifier("recipes.selection.empty.findNew")
    }

    private var scanActionChip: some View {
        ActionChip(label: "Scan", tint: AppColor.accentSystem, onTap: handleScan) {
            Image(systemName: "barcode.viewfinder")
                .font(.system(size: 18, weight: .medium))
                .foregroundStyle(AppColor.accentSystem)
        }
        .accessibilityIdentifier("recipes.selection.empty.scan")
    }

    private func selectionRow(_ ingredient: Ingredient, index: Int) -> some View {
        let selected = vm.isSelected(ingredient)
        return Button {
            handleToggle(ingredient)
        } label: {
            HStack(alignment: .center, spacing: 11) {
                RecipeEmojiChip(imageURL: ingredient.imageURL, emoji: ingredient.emoji, size: 42, radius: Radius.ingredientRowChip)
                VStack(alignment: .leading, spacing: 1) {
                    Text(ingredient.name)
                        .font(.system(size: 15, weight: .medium))
                        .kerning(-0.24)
                        .foregroundStyle(AppColor.textPrimary)
                        .lineLimit(1)
                        .truncationMode(.tail)
                    if let brand = ingredient.brand?.trimmedNonEmpty {
                        Text(brand)
                            .font(.system(size: 11.5, weight: .regular))
                            .kerning(-0.05)
                            .foregroundStyle(AppColor.textTertiary)
                            .lineLimit(1)
                            .truncationMode(.tail)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Text(kcalCaption(for: ingredient))
                    .font(.system(size: 12.5, weight: .regular).monospacedDigit())
                    .foregroundStyle(AppColor.textSecondary)
                    .lineLimit(1)
                selectionIndicator(selected: selected)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(selected ? AppColor.accentCarbs.opacity(0.08) : Color.clear)
            .animation(AppMotion.ease(duration: AppMotion.Duration.recipeFocusRing), value: selected)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(ingredient.name)\(selected ? ", selected" : "")")
        .accessibilityIdentifier(AccessibilityID.Recipes.Selection.rowID(at: index))
    }

    private func selectionIndicator(selected: Bool) -> some View {
        ZStack {
            if selected {
                Circle()
                    .fill(AppColor.accentCarbs)
                    .frame(width: 23, height: 23)
                    .overlay(
                        Image(systemName: "checkmark")
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(.white)
                    )
            } else {
                Circle()
                    .strokeBorder(AppColor.separator, lineWidth: 1.5)
                    .frame(width: 21, height: 21)
            }
        }
        .frame(width: 24, height: 24)
    }

    private func kcalCaption(for ingredient: Ingredient) -> String {
        let unit = MacroFormat.unitShort(isLiquid: ingredient.isLiquid ?? false)
        return "\(KcalFormat.plain(ingredient.per100g.kcal)) kcal/100\(unit)"
    }

    private func handleToggle(_ ingredient: Ingredient) {
        vm.toggle(ingredient)
    }

    private func handleClearFilter() {
        Self.logger.info("[Recipe] IngredientSelection.clearFilter tap")
        vm.clearQuery()
    }

    private func handleFilterReset() {
        guard !vm.query.isEmpty else { return }
        Self.logger.info("[Recipe] IngredientSelection.filterReset on pick")
        vm.clearQuery()
    }

    private func handleFindNew() {
        let seed = vm.query.trimmed
        Self.logger.info("[Recipe] IngredientSelection.findNew tap seedLength=\(seed.count, privacy: .public)")
        dismissKeyboard()
        onFindNew(seed)
    }

    private func handleScan() {
        Self.logger.info("[Recipe] IngredientSelection.scan tap")
        dismissKeyboard()
        onScan()
    }

    private func handleAdd() {
        let selection = vm.selectedIngredients(history: history, draftRows: exclusionRows)
        guard !selection.isEmpty else { return }
        Self.logger.info("[Recipe] IngredientSelection.add tap count=\(selection.count, privacy: .public)")
        dismissKeyboard()
        onAdd(selection)
    }

    private func handleBack() {
        Self.logger.info("[Recipe] IngredientSelection.back tap")
        dismissKeyboard()
        onBack()
    }

    private func dismissKeyboard() {
        filterFocused = false
        UIApplication.shared.sendAction(
            #selector(UIResponder.resignFirstResponder),
            to: nil,
            from: nil,
            for: nil
        )
    }
}

private struct FindNewRowPressStyle: ButtonStyle {

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .glassSurfaceBackground(radius: Radius.recipeCta)
            .pressTransform(
                isPressed: configuration.isPressed,
                restingOpacity: 1.0,
                pressedOpacity: 0.85,
                pressedScale: 0.99,
                duration: 0.14
            )
    }
}
