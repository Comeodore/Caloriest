import SwiftUI
import UIKit

struct IngredientSelectionView: View {

    let draft: RecipeDraftViewModel
    let history: [Ingredient]
    let foods: [Food]
    @Binding var picks: IngredientPicks
    let onBack: () -> Void
    let onAdd: ([Ingredient]) -> Void
    let onFindNew: (String) -> Void
    let onScan: () -> Void
    let onCreate: (String) -> Void
    let onExisting: (RecipeDraftViewModel.Row) -> Void

    @State private var vm = IngredientSelectionViewModel()
    @State private var frozenExclusionRows: [RecipeDraftViewModel.Row]?
    @State private var asksBeforeDiscard = false
    @FocusState private var filterFocused: Bool

    var body: some View {
        VStack(spacing: 0) {
            SheetHeader(
                title: String(localized: "Add ingredients"),
                leading: .back(onTap: handleBack),
                ctaTitle: String(localized: "Add"),
                ctaEnabled: vm.hasSelection,
                animatesCtaColor: true,
                topPadding: 6,
                onCta: handleAdd
            )
            FormHintLine(hint: hint)
            filterField
                .padding(.horizontal, 16)
                .padding(.top, 10)
            bodyRegion
        }
        .movesWithHint(hint)
        .safeAreaInset(edge: .bottom) {
            KeyboardDismissButton(visible: filterFocused, onTap: dismissKeyboard)
        }
        .background(OnbBackground().ignoresSafeArea())
        .onChange(of: picks.found) { _, _ in
            ingestSessionFound(proxy: nil)
        }
        .onChange(of: picks.filterResetToken) { _, _ in
            handleFilterReset()
        }
        .onChange(of: vm.selectedKeys) { _, _ in
            picks.hasTicked = vm.hasSelection
        }
        .toolbar(.hidden, for: .navigationBar)
        .alert("Discard your selection?", isPresented: $asksBeforeDiscard) {
            Button("Keep choosing", role: .cancel) {}
            Button("Discard selection", role: .destructive, action: onBack)
        } message: {
            Text("The selected ingredients are not in your recipe yet.")
        }
        .onAppear {
            frozenExclusionRows = draft.rows
            ingestSessionFound(proxy: nil)
        }
    }

    private func ingestSessionFound(proxy: ScrollViewProxy?) {
        for ingredient in picks.found where !vm.isSessionKnown(ingredient) {
            vm.ingestFound(ingredient, history: history, draftRows: exclusionRows)
        }
        vm.markSessionSeen(picks.found)
        guard let proxy, let key = vm.consumeLastFoundKey() else { return }
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(120))
            withAnimation(AppMotion.ease(duration: AppMotion.Duration.recipeFocusRing)) {
                proxy.scrollTo(key, anchor: .center)
            }
        }
    }

    private var hint: FormHint? {
        picks.alreadyAddedName.map { .note(String(localized: "“\($0)” is already in the recipe")) }
    }

    private var exclusionRows: [RecipeDraftViewModel.Row] {
        frozenExclusionRows ?? draft.rows
    }

    private var searchText: String? {
        vm.query.trimmedNonEmpty
    }

    private var filterField: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 18, weight: .medium))
                .foregroundStyle(AppColor.textSecondary)
            TextField("Search your products", text: $vm.query)
                .font(AppFont.body)
                .kerning(-0.43)
                .foregroundStyle(AppColor.textPrimary)
                .focused($filterFocused)
                .submitLabel(.search)
                .onSubmit(handleSubmit)
            if !vm.query.isEmpty {
                Button {
                    handleClearFilter()
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 17))
                        .foregroundStyle(AppColor.textTertiary)
                        .frame(width: 44, height: 44)
                        .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .padding(.trailing, -11)
            }
        }
        .padding(.horizontal, 11)
        .frame(minHeight: 44)
        .background(
            RoundedRectangle(cornerRadius: Radius.searchRow, style: .continuous)
                .fill(AppColor.bgTint)
        )
    }

    private var bodyRegion: some View {
        let listing = vm.listing(history: history, foods: foods, draftRows: exclusionRows)
        return ScrollViewReader { proxy in
            ScrollView {
                ZStack(alignment: .top) {
                    if searchText == nil {
                        page {
                            waysOn
                            found(listing)
                        }
                    } else {
                        page {
                            found(listing)
                            waysOn
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 12)
                .padding(.bottom, 24)
                .animation(
                    AppMotion.ease(duration: AppMotion.Duration.toastIn),
                    value: [searchText == nil, listing.isEmpty]
                )
            }
            .scrollBounceBehavior(.basedOnSize)
            .scrollDismissesKeyboard(.interactively)
            .scrollIndicators(.hidden)
            .onChange(of: picks.found) { _, _ in
                ingestSessionFound(proxy: proxy)
            }
        }
    }

    private func page(@ViewBuilder content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 18, content: content)
            .transition(.opacity)
    }

    @ViewBuilder
    private func found(_ listing: IngredientSelectionViewModel.Listing) -> some View {
        if listing.isEmpty {
            emptyNote
                .transition(.opacity)
        } else {
            lists(listing)
                .transition(.opacity)
        }
    }

    @ViewBuilder
    private func lists(_ listing: IngredientSelectionViewModel.Listing) -> some View {
        if !listing.recent.isEmpty {
            section(String(localized: "Recent ingredients"), items: listing.recent)
        }
        if !listing.products.isEmpty {
            section(String(localized: "Your products"), items: listing.products)
        }
        if !listing.inRecipe.isEmpty {
            VStack(alignment: .leading, spacing: 0) {
                RecipeFieldLabel(String(localized: "Already in this recipe"))
                rowsCard(listing.inRecipe, id: \.rowId, row: recipeRow)
            }
        }
    }

    private func section(_ title: String, items: [Ingredient]) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            RecipeFieldLabel(title)
            rowsCard(items, id: \.selectionKey, row: selectionRow)
        }
    }

    private func rowsCard<Item>(
        _ items: [Item],
        id: KeyPath<Item, some Hashable>,
        row: @escaping (Item) -> some View
    ) -> some View {
        GlassSurface(radius: Radius.recipeListCard, padding: 0) {
            LazyVStack(spacing: 0) {
                ForEach(items, id: id) { item in
                    row(item)
                        .hairlineBelow(item[keyPath: id] != items.last?[keyPath: id])
                }
            }
        }
    }

    private var emptyNote: some View {
        Text(emptyText)
            .font(AppFont.footnote)
            .foregroundStyle(AppColor.textSecondary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 4)
    }

    private var emptyText: String {
        if let searchText {
            return String(localized: "None of your products match “\(searchText)”.")
        }
        if exclusionRows.isEmpty {
            return String(localized: "Ingredients you add are kept here for the next recipe.")
        }
        return String(localized: "Everything you have is already in this recipe.")
    }

    private var waysOn: some View {
        VStack(spacing: 0) {
            entryRow(
                icon: "plus.magnifyingglass",
                title: searchText.map { String(localized: "Search online for “\($0)”") }
                    ?? String(localized: "Search online"),
                action: handleFindNew
            )
            .hairlineBelow(true)
            entryRow(
                icon: "barcode.viewfinder",
                title: String(localized: "Scan barcode"),
                action: handleScan
            )
            .hairlineBelow(true)
            entryRow(
                icon: "pencil",
                title: searchText.map { String(localized: "Create product “\($0)”") }
                    ?? String(localized: "Create product"),
                action: handleCreate
            )
        }
        .glassSurfaceBackground(radius: Radius.recipeCta)
    }

    private func entryRow(
        icon: String,
        title: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 11) {
                RoundedRectangle(cornerRadius: Radius.recipeIconBadge, style: .continuous)
                    .fill(AppColor.accentSystem.opacity(0.16))
                    .frame(width: 32, height: 32)
                    .overlay(
                        Image(systemName: icon)
                            .font(.system(size: 18, weight: .medium))
                            .foregroundStyle(AppColor.accentSystem)
                    )
                Text(title)
                    .font(AppFont.rowTitle)
                    .kerning(-0.24)
                    .foregroundStyle(AppColor.textPrimary)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "chevron.right")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(AppColor.textTertiary)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 11)
            .contentShape(Rectangle())
        }
        .buttonStyle(EntryRowPressStyle())
    }

    private func recipeRow(_ row: RecipeDraftViewModel.Row) -> some View {
        Button {
            handleExisting(row)
        } label: {
            HStack(alignment: .center, spacing: 11) {
                FoodEmojiChip.recipe(imageURL: row.imageURL, emoji: row.emoji, size: 42, radius: Radius.ingredientRowChip)
                IngredientRowTitle(name: row.name, brand: row.brand)
                Image(systemName: "chevron.right")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(AppColor.textTertiary)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func selectionRow(_ ingredient: Ingredient) -> some View {
        let selected = vm.isSelected(ingredient)
        return Button {
            handleToggle(ingredient)
        } label: {
            HStack(alignment: .center, spacing: 11) {
                FoodEmojiChip.recipe(imageURL: ingredient.imageURL, emoji: ingredient.emoji, size: 42, radius: Radius.ingredientRowChip)
                IngredientRowTitle(name: ingredient.name, brand: ingredient.brand)
                kcalCaption(for: ingredient)
                selectionIndicator(selected: selected)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(selected ? AppColor.accentCarbs.opacity(0.08) : Color.clear)
            .animation(AppMotion.ease(duration: AppMotion.Duration.recipeFocusRing), value: selected)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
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

    private func kcalCaption(for ingredient: Ingredient) -> some View {
        Text(Quantity.kcalPer100(ingredient.per100g.kcal, isLiquid: ingredient.isLiquid))
            .font(.system(size: 12.5).monospacedDigit())
            .foregroundStyle(AppColor.textSecondary)
            .lineLimit(1)
    }

    private func handleToggle(_ ingredient: Ingredient) {
        vm.toggle(ingredient)
        picks.alreadyAddedName = nil
    }

    private func handleClearFilter() {
        vm.clearQuery()
        filterFocused = true
    }

    private func handleFilterReset() {
        guard !vm.query.isEmpty else { return }
        vm.clearQuery()
    }

    private func handleSubmit() {
        guard searchText != nil else { return }
        handleFindNew()
    }

    private func handleFindNew() {
        let seed = vm.query.trimmed
        dismissKeyboard()
        onFindNew(seed)
    }

    private func handleCreate() {
        let name = vm.query.trimmed
        dismissKeyboard()
        onCreate(name)
    }

    private func handleExisting(_ row: RecipeDraftViewModel.Row) {
        dismissKeyboard()
        onExisting(row)
    }

    private func handleScan() {
        dismissKeyboard()
        onScan()
    }

    private func handleAdd() {
        let selection = vm.selectedIngredients(history: history, foods: foods, draftRows: exclusionRows)
        guard !selection.isEmpty else { return }
        dismissKeyboard()
        onAdd(selection)
    }

    private func handleBack() {
        dismissKeyboard()
        guard !vm.hasSelection else {
            asksBeforeDiscard = true
            return
        }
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

private struct EntryRowPressStyle: ButtonStyle {

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .pressTransform(
                isPressed: configuration.isPressed,
                restingOpacity: 1.0,
                pressedOpacity: 0.85,
                pressedScale: 0.99,
                duration: 0.14
            )
    }
}
