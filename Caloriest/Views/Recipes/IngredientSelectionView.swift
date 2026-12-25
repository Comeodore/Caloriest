import SwiftUI

private enum PickList {
    case recent
    case products
}

private struct PickRowID: Hashable {
    let list: PickList
    let key: String
}

private extension Ingredient {

    subscript(list: PickList) -> PickRowID {
        PickRowID(list: list, key: selectionKey)
    }
}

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
    @State private var hint: FormHint?
    @FocusState private var filterFocused: Bool

    var body: some View {
        let listing = vm.listing(history: history, foods: foods, draftRows: exclusionRows)
        return VStack(spacing: 0) {
            SheetHeader(
                title: String(localized: "Add ingredients"),
                leading: .back(onTap: handleBack)
            )
            filterField
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 4)
            bodyRegion(listing)
        }
        .onChange(of: picks.alreadyAddedName, initial: true) { _, name in
            guard name != nil else { return }
            hint = .alreadyInRecipe
            picks.alreadyAddedName = nil
        }
        .background(OnbBackground().ignoresSafeArea())
        .overlay(alignment: .bottom) {
            addPill(listing.selected)
                .frame(maxHeight: .infinity, alignment: .bottom)
                .ignoresSafeArea(.keyboard, edges: filterFocused ? [] : .bottom)
        }
        .overlay(alignment: .bottom) {
            KeyboardBar(isTyping: filterFocused)
                .padding(.horizontal, 16)
                .padding(.bottom, 10)
        }
        .onChange(of: picks.found) { _, _ in
            ingestSessionFound(proxy: nil)
        }
        .onChange(of: picks.filterResetToken) { _, _ in
            handleFilterReset()
        }
        .onChange(of: vm.selectedKeys) { _, _ in
            picks.hasTicked = vm.hasSelection
        }
        .hintToast($hint)
        .toolbar(.hidden, for: .navigationBar)
        .discardAlert(
            "Discard your selection?",
            message: "The selected ingredients are not in your recipe yet.",
            keepTitle: "Keep choosing",
            discardTitle: "Discard selection",
            isPresented: $asksBeforeDiscard,
            onDiscard: onBack
        )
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
                proxy.scrollTo(PickRowID(list: .recent, key: key), anchor: .center)
            }
        }
    }

    private var exclusionRows: [RecipeDraftViewModel.Row] {
        frozenExclusionRows ?? draft.rows
    }

    private var searchText: String? {
        vm.query.trimmedNonEmpty
    }

    private var filterField: some View {
        SearchField(
            placeholder: "Search in your products",
            text: $vm.query,
            isFocused: $filterFocused,
            onSubmit: handleSubmit,
            onClear: handleClearFilter
        )
    }

    private func addPill(_ selected: [Ingredient]) -> some View {
        let count = selected.count
        return ZStack {
            if count > 0 {
                CountPill(title: "Add \(count) ingredients", count: count, systemImage: "plus") {
                    handleAdd(selected)
                }
                    .padding(.bottom, 22)
                    .transition(.offset(y: 26).combined(with: .opacity))
            }
        }
        .animation(AppMotion.ease(duration: AppMotion.Duration.segmentedThumb), value: count > 0)
    }

    private func bodyRegion(_ listing: IngredientSelectionViewModel.Listing) -> some View {
        ScrollViewReader { proxy in
            ScrollView {
                ZStack(alignment: .top) {
                    if searchText == nil {
                        page { resting(listing) }
                    } else if listing.isEmpty {
                        noMatches
                            .transition(.opacity)
                    } else {
                        page { results(listing) }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.top, 4)
                .padding(.bottom, vm.hasSelection || filterFocused ? 96 : 28)
                .animation(
                    AppMotion.ease(duration: AppMotion.Duration.toastIn),
                    value: [searchText == nil, listing.isEmpty]
                )
            }
            .scrollBounceBehavior(.basedOnSize)
            .scrollDismissesKeyboard(.interactively)
            .scrollIndicators(.hidden)
            .edgeFade(top: EdgeFade.underHeader, bottom: vm.hasSelection && !filterFocused ? .aboveScreenEdge(96) : .open)
            .animation(AppMotion.ease(duration: AppMotion.Duration.segmentedThumb), value: vm.hasSelection)
            .onChange(of: picks.found) { _, _ in
                ingestSessionFound(proxy: proxy)
            }
        }
    }

    private func page(@ViewBuilder content: () -> some View) -> some View {
        LazyVStack(alignment: .leading, spacing: 0, content: content)
            .transition(.opacity)
    }

    @ViewBuilder
    private func resting(_ listing: IngredientSelectionViewModel.Listing) -> some View {
        NewProductChips(onScan: handleScan, onSearchOnline: handleFindNew, onCreate: handleCreate)
        .padding(.top, 8)
        if listing.isEmpty {
            nothingToPick
        } else {
            lists(listing)
        }
    }

    @ViewBuilder
    private func results(_ listing: IngredientSelectionViewModel.Listing) -> some View {
        lists(listing)
        searchOnlineRow
            .padding(.top, 12)
        NewProductChips(onScan: handleScan, onCreate: handleCreate)
        .padding(.top, 9)
    }

    private var noMatches: some View {
        AddEmptyStateView(title: String(localized: "Not in your products"), topAnchored: true, systemImage: nil) {
            VStack(spacing: 9) {
                searchOnlineRow
                NewProductChips(onScan: handleScan, onCreate: handleCreate)
            }
        }
    }

    @ViewBuilder
    private func lists(_ listing: IngredientSelectionViewModel.Listing) -> some View {
        if !listing.recent.isEmpty {
            SectionHeading("Recent ingredients")
            selectionRows(listing.recent, in: .recent)
        }
        if !listing.products.isEmpty {
            SectionHeading("Your products")
            selectionRows(listing.products, in: .products)
        }
        if !listing.inRecipe.isEmpty {
            SectionHeading("Already in this recipe")
            recipeRows(listing.inRecipe)
        }
    }

    private var nothingToPick: some View {
        Group {
            if exclusionRows.isEmpty {
                ContentUnavailableView(
                    "No products yet",
                    systemImage: "tray",
                    description: Text("Ingredients you add are kept here for the next recipe.")
                )
            } else {
                ContentUnavailableView("Everything you have is already in this recipe.", systemImage: "checkmark.circle")
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 32)
    }

    private var searchOnlineRow: some View {
        DbSearchRow(query: vm.query, onTap: handleFindNew)
    }

    private func selectionRows(_ items: [Ingredient], in list: PickList) -> some View {
        ForEach(Array(items.enumerated()), id: \.element[list]) { index, ingredient in
            SelectRow(
                thumb: .food(imageURL: ingredient.imageURL, emoji: ingredient.emoji),
                name: ingredient.name,
                brand: ingredient.brand,
                serving: Quantity.amount(100, isLiquid: ingredient.isLiquid),
                kcal: ingredient.per100g.kcal,
                picked: vm.isSelected(ingredient),
                isEstimate: ingredient.source == .gemini
            ) {
                handleToggle(ingredient)
            }
            .hairlineBelow(index < items.count - 1)
            .glassSurfaceRow(index, of: items.count)
        }
    }

    private func recipeRows(_ rows: [RecipeDraftViewModel.Row]) -> some View {
        ForEach(Array(rows.enumerated()), id: \.element.rowId) { index, row in
            recipeRow(row)
                .hairlineBelow(index < rows.count - 1)
                .glassSurfaceRow(index, of: rows.count)
        }
    }

    private func recipeRow(_ row: RecipeDraftViewModel.Row) -> some View {
        Button {
            handleExisting(row)
        } label: {
            HStack(alignment: .center, spacing: 10) {
                FoodEmojiChip(imageURL: row.imageURL, emoji: row.emoji)
                IngredientRowTitle(
                    name: row.name,
                    brand: row.brand,
                    amount: Quantity.kcalPer100(row.per100g.kcal, isLiquid: row.isLiquid)
                )
                Image(systemName: "chevron.right")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(AppColor.textTertiary)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .contentShape(Rectangle())
        }
        .buttonStyle(.rowHighlight)
    }

    private func handleToggle(_ ingredient: Ingredient) {
        vm.toggle(ingredient)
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

    private func handleAdd(_ selected: [Ingredient]) {
        guard !selected.isEmpty else { return }
        dismissKeyboard()
        onAdd(selected)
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
        Keyboard.dismiss()
    }
}
