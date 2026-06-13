import CaloriestShared
import OSLog
import SwiftUI
import UIKit

struct IngredientSelectionView: View {

    private static let logger: Logger = .caloriest(.recipe)

    let draft: RecipeDraftViewModel
    let history: [Ingredient]
    let onBack: () -> Void
    let onAdd: ([Ingredient]) -> Void
    let onFindNew: () -> Void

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
            ScrollView {
                content
            }
            .scrollBounceBehavior(.basedOnSize)
            .scrollDismissesKeyboard(.interactively)
            .scrollIndicators(.hidden)
        }
        .background(OnbBackground().ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(AccessibilityID.Recipes.Selection.view)
        .onAppear {
            frozenExclusionRows = draft.rows
            Self.logger
                .info(
                    "[Recipe] IngredientSelection.appear history=\(history.count, privacy: .public) draftRows=\(draft.rows.count, privacy: .public)"
                )
        }
        .onDisappear {
            Self.logger.info("[Recipe] IngredientSelection.disappear")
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
                    .overlay(PlusMagnifyingGlassIcon(size: 18, color: AppColor.accentSystem))
                VStack(alignment: .leading, spacing: 1) {
                    Text("Find new ingredient")
                        .font(AppFont.rowTitle)
                        .kerning(-0.24)
                        .foregroundStyle(AppColor.textPrimary)
                    Text("Search the database or scan a barcode")
                        .font(.system(size: 11.5, weight: .regular))
                        .kerning(-0.05)
                        .foregroundStyle(AppColor.textTertiary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                ChevronRightIcon(size: 14, color: AppColor.textTertiary)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 11)
            .contentShape(Rectangle())
        }
        .buttonStyle(FindNewRowPressStyle())
        .accessibilityLabel("Find new ingredient")
        .accessibilityIdentifier(AccessibilityID.Recipes.Selection.findNewRow)
    }

    private var filterField: some View {
        HStack(spacing: 8) {
            MagnifyingGlassIcon(size: 18, color: AppColor.textSecondary)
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
                    XmarkCircleFillIcon(size: 17, color: AppColor.textTertiary)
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

    @ViewBuilder
    private var content: some View {
        if history.isEmpty {
            centeredEmptyState(
                ContentUnavailableView(
                    "Nothing here yet",
                    systemImage: "tray.full",
                    description: Text("Find your first ingredient — it lands in your history for next time.")
                )
            )
        } else if availableIngredients.isEmpty {
            centeredEmptyState(
                ContentUnavailableView(
                    "All your ingredients are in this recipe",
                    systemImage: "checkmark.circle.fill",
                    description: Text("Find a new one to keep building.")
                )
            )
        } else if filteredIngredients.isEmpty {
            centeredEmptyState(
                ContentUnavailableView(
                    "No matches for “\(vm.query.trimmed)”",
                    systemImage: "magnifyingglass",
                    description: Text("Try different words, or find a new ingredient.")
                )
            )
        } else {
            VStack(alignment: .leading, spacing: 0) {
                RecipeFieldLabel("Your recent ingredients")
                GlassSurface(radius: Radius.recipeListCard, padding: 0) {
                    VStack(spacing: 0) {
                        ForEach(Array(filteredIngredients.enumerated()), id: \.element.id) { index, ingredient in
                            selectionRow(ingredient, index: index)
                                .hairlineBelow(index < filteredIngredients.count - 1)
                        }
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 12)
            .padding(.bottom, 24)
        }
    }

    private func centeredEmptyState(_ unavailable: ContentUnavailableView<some View, some View, some View>) -> some View {
        unavailable
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 16)
            .containerRelativeFrame(.vertical)
            .accessibilityIdentifier(AccessibilityID.Recipes.Selection.emptyState)
    }

    private func selectionRow(_ ingredient: Ingredient, index: Int) -> some View {
        let selected = vm.isSelected(ingredient)
        return Button {
            handleToggle(ingredient)
        } label: {
            HStack(alignment: .center, spacing: 11) {
                RecipeEmojiChip(emoji: ingredient.emoji, size: 32, radius: Radius.recipeIconBadge)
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
                    .overlay(CheckmarkIcon(size: 12, color: .white))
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

    private func handleFindNew() {
        Self.logger.info("[Recipe] IngredientSelection.findNew tap")
        dismissKeyboard()
        onFindNew()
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
