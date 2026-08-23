import SwiftUI

struct AddFoodLandingView: View {

    private enum RegionPhase: Equatable {
        case resting
        case results
        case empty
    }

    private struct Phases: Equatable {
        var products: RegionPhase
        var recipes: RegionPhase

        func value(for tab: AddCartTab) -> RegionPhase {
            tab == .products ? products : recipes
        }
    }

    private static let recentCap = 5
    private static let warmCap = 20

    let meal: Meal
    let uid: String
    let day: CalendarDay
    let libraryFoods: [Food]
    let dishes: [Dish]
    let recentDiary: [DiaryEntry]
    @Binding var route: [AddSheetRoute]
    @Binding var cart: [CartItem]
    @Binding var extraRecents: [CartItem]
    @Binding var query: String
    let onCancel: () -> Void
    let onCommitFixedRecipe: (CartItem) -> Void

    @State private var tab: AddCartTab = .products
    @State private var recipeBuilderOpen = false
    @State private var recipeBuilderSeed = ""
    @State private var foodRepository: FoodRepositoryProtocol = RepositoryFactory.foodRepository()
    @State private var prefetcher = FoodImagePrefetcher()
    @State private var cartInteractionToken = 0
    @State private var shownPhases = Phases(products: .resting, recipes: .resting)
    @State private var displayedProductHits: [Food] = []
    @State private var displayedRecipeHits: [Dish] = []
    @FocusState private var searchFocused: Bool

    var body: some View {
        VStack(spacing: 0) {
            SheetHeader(
                title: "Add to \(meal.displayName)",
                leading: .cancel(onTap: onCancel)
            )
            fixedHeader
            bodyRegion
        }
        .background(SheetBackground().ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
        .overlay(alignment: .bottom) { commitBarOverlay }
        .overlay(alignment: .bottom) {
            KeyboardDismissButton(visible: searchFocused, onTap: dismissKeyboard)
        }
        .fullScreenCover(isPresented: $recipeBuilderOpen) {
            RecipeBuilderCover(uid: uid, seedName: recipeBuilderSeed)
        }
        .onAppear {
            warmProductImages()
        }
        .onChange(of: warmTargets) { _, _ in
            warmProductImages()
        }
        .onChange(of: productHits) { _, hits in
            guard searching, !hits.isEmpty else { return }
            displayedProductHits = hits
        }
        .onChange(of: recipeHits) { _, hits in
            guard searching, !hits.isEmpty else { return }
            displayedRecipeHits = hits
        }
        .onChange(of: livePhases) { _, phases in
            withAnimation(AppMotion.ease(duration: AppMotion.Duration.toastIn)) {
                shownPhases = phases
            }
        }
        .onDisappear {
            prefetcher.stop()
        }
    }

    private var fixedHeader: some View {
        VStack(spacing: 0) {
            SegmentedControl(
                AddCartTab.allCases.map { ($0, $0.displayName) },
                selection: tabBinding,
                extraThumbShadow: true
            )
            .padding(.horizontal, 16)
            .padding(.top, 8)
            .padding(.bottom, 12)

            searchPill
                .padding(.horizontal, 16)
                .padding(.top, 5)
                .padding(.bottom, 4)
        }
    }

    private var bodyRegion: some View {
        ZStack(alignment: .top) {
            tabRegion(for: .products)
            tabRegion(for: .recipes)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .animation(AppMotion.ease(duration: AppMotion.Duration.segmentedThumb), value: tab)
    }

    private func tabRegion(for regionTab: AddCartTab) -> some View {
        let active = tab == regionTab
        let phase = shownPhases.value(for: regionTab)
        return ZStack(alignment: .top) {
            scroll { restingContent(for: regionTab) }
                .opacity(phase == .resting ? 1 : 0)
                .allowsHitTesting(phase == .resting)
            if phase == .results {
                scroll { searchContent(for: regionTab) }
                    .transition(.opacity)
            }
            if phase == .empty {
                emptyRegion(for: regionTab)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                    .padding(.horizontal, 16)
                    .transition(.opacity)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .animation(nil, value: extraRecentsKey)
        .opacity(active ? 1 : 0)
        .allowsHitTesting(active)
    }

    @ViewBuilder
    private func emptyRegion(for regionTab: AddCartTab) -> some View {
        if regionTab == .products {
            productsEmpty
        } else {
            recipesEmpty
        }
    }

    private func scroll(@ViewBuilder content: () -> some View) -> some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 0) {
                content()
                    .padding(.horizontal, 16)
                    .padding(.top, 4)
                    .padding(.bottom, cart.isEmpty ? 28 : 96)
            }
        }
        .scrollDismissesKeyboard(.interactively)
        .scrollIndicators(.hidden)
    }

    private func restingContent(for regionTab: AddCartTab) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            if regionTab == .products {
                actionTilesBlock
                productsResting
            } else {
                recipesResting
            }
        }
        .animation(nil, value: extraRecentsKey)
    }

    private func searchContent(for regionTab: AddCartTab) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            if regionTab == .products {
                productsSearch
            } else {
                recipesSearch
            }
        }
        .animation(nil, value: extraRecentsKey)
    }

    private var searching: Bool {
        !normalizedQuery.isEmpty
    }

    private var normalizedQuery: String {
        query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }

    private var livePhases: Phases {
        Phases(products: phase(for: .products), recipes: phase(for: .recipes))
    }

    private func phase(for regionTab: AddCartTab) -> RegionPhase {
        guard searching else { return .resting }
        let empty = regionTab == .products ? productHits.isEmpty : recipeHits.isEmpty
        return empty ? .empty : .results
    }

    private var extraRecentsKey: String {
        extraRecents.map(\.id).joined(separator: "|")
    }

    private var tabBinding: Binding<AddCartTab> {
        Binding(
            get: { tab },
            set: { handleTabChange($0) }
        )
    }

    private var actionTilesBlock: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 6) {
                Image(systemName: "plus.circle")
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(AppColor.textSecondary)
                Text("Add a new product")
                    .font(AppFont.eyebrow)
                    .kerning(0.55)
                    .textCase(.uppercase)
                    .foregroundStyle(AppColor.textSecondary)
            }
            .padding(.horizontal, 4)
            .padding(.top, 16)
            HStack(spacing: 9) {
                ActionChip(label: "Scan", tint: AppColor.accentSystem, onTap: handleScanTap) {
                    Image(systemName: "barcode.viewfinder")
                        .font(.system(size: 18, weight: .medium))
                        .foregroundStyle(AppColor.accentSystem)
                }
                ActionChip(label: "Search online", tint: AppColor.accentCarbs, onTap: handleSearchDbTap) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 18, weight: .medium))
                        .foregroundStyle(AppColor.accentCarbs)
                }
                ActionChip(label: "Custom", tint: AppColor.accentCarbs, onTap: handleCustomTap) {
                    Image(systemName: "pencil")
                        .font(.system(size: 18, weight: .medium))
                        .foregroundStyle(AppColor.accentCarbs)
                }
            }
        }
    }

    private var searchPill: some View {
        HStack(spacing: 6) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 18, weight: .medium))
                .foregroundStyle(AppColor.textSecondary)
            TextField(searchPlaceholder, text: $query)
                .font(AppFont.body)
                .kerning(-0.43)
                .foregroundStyle(AppColor.textPrimary)
                .focused($searchFocused)
                .autocorrectionDisabled()
            if !query.isEmpty {
                Button {
                    query = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 17))
                        .foregroundStyle(AppColor.textTertiary)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 11)
        .frame(height: 40)
        .background(
            RoundedRectangle(cornerRadius: Radius.searchRow, style: .continuous)
                .fill(AppColor.bgTint)
        )
    }

    private var searchPlaceholder: String {
        tab == .products ? "Search in your products" : "Search in your recipes"
    }

    private var productsResting: some View {
        VStack(alignment: .leading, spacing: 0) {
            let sessionItems = sessionProductItems
            let recent = recentProducts
            if !sessionItems.isEmpty || !recent.isEmpty {
                eyebrow("Recent in \(meal.displayName)")
                listCard {
                    sessionFoodRows(sessionItems, hasFollowing: !recent.isEmpty)
                    foodRows(recent)
                }
            }
            let rest = pickedFirst(restProducts, isPicked: isPickedFood)
            if !rest.isEmpty {
                eyebrow("Recently used")
                listCard {
                    foodRows(rest)
                }
            }
            if sessionItems.isEmpty, recent.isEmpty, rest.isEmpty {
                ContentUnavailableView(
                    "No products yet",
                    systemImage: "tray"
                )
                .frame(maxWidth: .infinity)
                .padding(.vertical, 32)
            }
        }
    }

    private var productsSearch: some View {
        VStack(alignment: .leading, spacing: 0) {
            let hits = displayedProductHits
            if !hits.isEmpty {
                eyebrow("In your products")
                listCard {
                    foodRows(hits)
                }
            }
            DbSearchRow(onTap: handleSearchDbTap)
                .padding(.top, 12)
        }
    }

    private var productsEmpty: some View {
        AddEmptyStateView(
            title: "Not in your saved products",
            message: "Choose one of the options below.",
            topAnchored: true
        ) {
            ActionChip(label: "Scan", tint: AppColor.accentSystem, onTap: handleScanTap) {
                Image(systemName: "barcode.viewfinder")
                    .font(.system(size: 18, weight: .medium))
                    .foregroundStyle(AppColor.accentSystem)
            }
            ActionChip(label: "Search online", tint: AppColor.accentCarbs, onTap: handleSearchDbTap) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 18, weight: .medium))
                    .foregroundStyle(AppColor.accentCarbs)
            }
            ActionChip(label: "Custom", tint: AppColor.accentCarbs, onTap: handleCustomTap) {
                Image(systemName: "pencil")
                    .font(.system(size: 18, weight: .medium))
                    .foregroundStyle(AppColor.accentCarbs)
            }
        }
    }

    private var recipesResting: some View {
        VStack(alignment: .leading, spacing: 0) {
            let sessionItems = sessionRecipeItems
            let recent = recentRecipes
            if !sessionItems.isEmpty || !recent.isEmpty {
                eyebrow("Recent in \(meal.displayName)")
                listCard {
                    sessionRecipeRows(sessionItems, hasFollowing: !recent.isEmpty)
                    recipeRows(recent)
                }
            }
            let rest = pickedFirst(restRecipes, isPicked: isPickedRecipe)
            if !rest.isEmpty {
                eyebrow("Recently used")
                listCard {
                    recipeRows(rest)
                }
            }
            if sessionItems.isEmpty, recent.isEmpty, rest.isEmpty {
                ContentUnavailableView(
                    "No recipes yet",
                    systemImage: "book.pages"
                )
                .frame(maxWidth: .infinity)
                .padding(.vertical, 32)
            }
        }
    }

    private var recipesSearch: some View {
        VStack(alignment: .leading, spacing: 0) {
            let hits = displayedRecipeHits
            if !hits.isEmpty {
                eyebrow("Your recipes")
                listCard {
                    recipeRows(hits)
                }
            }
        }
    }

    private var recipesEmpty: some View {
        AddEmptyStateView(
            title: "No matching recipes",
            message: "Build it once and reuse it any time.",
            topAnchored: true
        ) {
            NewRecipeButton(tint: AppColor.accentCarbs, onTap: handleCreateRecipe)
        }
    }

    private var commitBarOverlay: some View {
        ZStack {
            if !cart.isEmpty {
                CommitBar(count: cart.count, onTap: handleCommitBarTap)
                    .padding(.bottom, 22)
                    .transition(.offset(y: 26).combined(with: .opacity))
            }
        }
        .animation(AppMotion.ease(duration: AppMotion.Duration.segmentedThumb), value: cartInteractionToken)
    }

    private func foodRows(_ foods: [Food]) -> some View {
        ForEach(Array(foods.enumerated()), id: \.element.id) { index, food in
            SelectRow(
                thumb: .food(imageURL: food.imageURL, emoji: food.emoji),
                name: food.name,
                brand: food.brand,
                serving: "100 \(MacroFormat.unitShort(isLiquid: food.isLiquid ?? false))",
                kcal: food.per100g.kcal,
                picked: isPickedFood(food)
            ) {
                toggleFood(food)
            }
            .contextMenu {
                NutritionBasisMenuPicker(portionGrams: food.defaultServingG, isLiquid: food.isLiquid ?? false)
                deleteMenuItem(foodId: food.id)
            } preview: {
                FoodPreviewCard(food: food)
            }
            .hairlineBelow(index < foods.count - 1)
        }
    }

    @ViewBuilder
    private func deleteMenuItem(foodId: String?) -> some View {
        if let foodId {
            Button(role: .destructive) {
                DeferredMenuAction.run {
                    deleteFromLibrary(foodId: foodId)
                }
            } label: {
                Label("Delete from products", systemImage: "trash")
            }
        }
    }

    private func removeFromListMenuItem(_ item: CartItem) -> some View {
        Button {
            DeferredMenuAction.run {
                removeFromList(itemId: item.id)
            }
        } label: {
            Label("Remove from list", systemImage: "minus.circle")
        }
    }

    private func removeFromList(itemId: String) {
        cart.removeAll { $0.id == itemId }
        extraRecents.removeAll { $0.id == itemId }
    }

    private func deleteFromLibrary(foodId: String) {
        cart.removeAll { $0.id == "food.lib.\(foodId)" }
        extraRecents.removeAll { $0.id == "food.lib.\(foodId)" }
        let repository = foodRepository
        let owner = uid
        Task { try? await repository.deleteFood(foodId: foodId, uid: owner) }
    }

    private func libraryFoodId(of item: CartItem) -> String? {
        guard case let .food(selected) = item, case let .ownLibrary(foodId) = selected.provenance else {
            return nil
        }
        return foodId
    }

    private func sessionFoodRows(_ items: [CartItem], hasFollowing: Bool) -> some View {
        ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
            SelectRow(
                cartItem: item,
                picked: isInCart(item)
            ) {
                toggleSessionItem(item)
            }
            .contextMenu {
                sessionBasisPicker(item)
                if let foodId = libraryFoodId(of: item) {
                    deleteMenuItem(foodId: foodId)
                } else {
                    removeFromListMenuItem(item)
                }
            } preview: {
                sessionPreviewCard(item)
            }
            .hairlineBelow(hasFollowing || index < items.count - 1)
            .transition(.opacity)
        }
    }

    @ViewBuilder
    private func sessionPreviewCard(_ item: CartItem) -> some View {
        if let live = sessionLiveFood(item) {
            FoodPreviewCard(food: live)
        } else if let card = FoodPreviewCard(cartItem: item) {
            card
        }
    }

    private func sessionLiveFood(_ item: CartItem) -> Food? {
        guard let foodId = libraryFoodId(of: item) else { return nil }
        return libraryFoods.first { $0.id == foodId }
    }

    private func sessionBasisPicker(_ item: CartItem) -> NutritionBasisMenuPicker {
        guard let live = sessionLiveFood(item) else {
            return NutritionBasisMenuPicker(portionGrams: item.portionGrams, isLiquid: item.isLiquid)
        }
        return NutritionBasisMenuPicker(portionGrams: live.defaultServingG, isLiquid: live.isLiquid ?? false)
    }

    private func sessionRecipeRows(_ items: [CartItem], hasFollowing: Bool) -> some View {
        ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
            SelectRow(
                cartItem: item,
                picked: isInCart(item)
            ) {
                toggleSessionItem(item)
            }
            .hairlineBelow(hasFollowing || index < items.count - 1)
            .transition(.opacity)
        }
    }

    private func recipeRows(_ recipes: [Dish]) -> some View {
        ForEach(Array(recipes.enumerated()), id: \.element.id) { index, dish in
            SelectRow(
                thumb: .recipe(imageURL: dish.imageURL, emoji: dish.emoji),
                name: dish.name,
                brand: nil,
                serving: recipeServing(dish),
                kcal: recipeKcal(dish),
                picked: isPickedRecipe(dish)
            ) {
                toggleRecipe(dish)
            }
            .hairlineBelow(index < recipes.count - 1)
        }
    }

    private func listCard(@ViewBuilder content: @escaping () -> some View) -> some View {
        GlassSurface(radius: Radius.listGroupCard, padding: 0) {
            VStack(spacing: 0) {
                content()
            }
        }
    }

    private func eyebrow(_ text: String) -> some View {
        Text(text)
            .font(AppFont.eyebrow)
            .kerning(0.55)
            .textCase(.uppercase)
            .foregroundStyle(AppColor.textSecondary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 4)
            .padding(.top, 16)
            .padding(.bottom, 8)
    }

    private var sessionProductItems: [CartItem] {
        extraRecents.filter { if case .food = $0 { return true }; return false }
    }

    private var sessionRecipeItems: [CartItem] {
        extraRecents.filter { if case .recipe = $0 { return true }; return false }
    }

    private var recentProducts: [Food] {
        let recentIds = recentFoodIds()
        var ordered: [Food] = []
        var seen = Set<String>()
        for id in recentIds {
            guard let food = libraryFoods.first(where: { $0.id == id }), !seen.contains(id) else { continue }
            seen.insert(id)
            ordered.append(food)
            if ordered.count >= Self.recentCap { break }
        }
        return ordered
    }

    private var restProducts: [Food] {
        let recentIds = Set(recentProducts.compactMap(\.id))
        let candidates = libraryFoods.filter { food in
            guard let id = food.id else { return true }
            return !recentIds.contains(id)
        }
        return sortedByUsageRecency(candidates, recencyRank: foodRecencyRank()) { $0.id }
    }

    private var productHits: [Food] {
        let needle = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return libraryFoods.filter { food in
            food.name.lowercased().contains(needle)
                || (food.brand?.lowercased().contains(needle) ?? false)
        }
    }

    private var recentRecipes: [Dish] {
        let recentIds = recentDishIds()
        var ordered: [Dish] = []
        var seen = Set<String>()
        for id in recentIds {
            guard let dish = dishes.first(where: { $0.id == id }), !seen.contains(id) else { continue }
            seen.insert(id)
            ordered.append(dish)
            if ordered.count >= Self.recentCap { break }
        }
        return ordered
    }

    private var restRecipes: [Dish] {
        let recentIds = Set(recentRecipes.compactMap(\.id))
        let candidates = dishes.filter { dish in
            guard let id = dish.id else { return true }
            return !recentIds.contains(id)
        }
        return sortedByUsageRecency(candidates, recencyRank: dishRecencyRank()) { $0.id }
    }

    private var recipeHits: [Dish] {
        let needle = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return dishes.filter { $0.name.lowercased().contains(needle) }
    }

    private func recentFoodIds() -> [String] {
        var ids: [String] = []
        for entry in recentDiary where entry.meal == meal {
            guard let path = entry.foodId else { continue }
            let bareId = path.contains("/") ? String(path.split(separator: "/").last ?? "") : path
            guard !bareId.isEmpty else { continue }
            ids.append(bareId)
        }
        return ids
    }

    private func recentDishIds() -> [String] {
        var ids: [String] = []
        for entry in recentDiary where entry.meal == meal {
            guard let path = entry.dishId else { continue }
            let bareId = path.contains("/") ? String(path.split(separator: "/").last ?? "") : path
            guard !bareId.isEmpty else { continue }
            ids.append(bareId)
        }
        return ids
    }

    private func bareId(_ path: String) -> String {
        path.contains("/") ? String(path.split(separator: "/").last ?? "") : path
    }

    private func foodRecencyRank() -> [String: Int] {
        var rank: [String: Int] = [:]
        var next = 0
        for entry in recentDiary {
            guard let path = entry.foodId else { continue }
            let id = bareId(path)
            guard !id.isEmpty, rank[id] == nil else { continue }
            rank[id] = next
            next += 1
        }
        return rank
    }

    private func dishRecencyRank() -> [String: Int] {
        var rank: [String: Int] = [:]
        var next = 0
        for entry in recentDiary {
            guard let path = entry.dishId else { continue }
            let id = bareId(path)
            guard !id.isEmpty, rank[id] == nil else { continue }
            rank[id] = next
            next += 1
        }
        return rank
    }

    private func sortedByUsageRecency<T>(
        _ items: [T],
        recencyRank: [String: Int],
        id: (T) -> String?
    ) -> [T] {
        items.enumerated().sorted { lhs, rhs in
            let lhsRank = id(lhs.element).flatMap { recencyRank[$0] }
            let rhsRank = id(rhs.element).flatMap { recencyRank[$0] }
            switch (lhsRank, rhsRank) {
            case let (l?, r?): return l < r
            case (_?, nil): return true
            case (nil, _?): return false
            case (nil, nil): return lhs.offset < rhs.offset
            }
        }
        .map(\.element)
    }

    private func lastUsedGrams(foodId: String) -> Double? {
        for entry in recentDiary {
            guard let path = entry.foodId, bareId(path) == foodId else { continue }
            return entry.grams
        }
        return nil
    }

    private func lastUsedGrams(dishId: String) -> Double? {
        for entry in recentDiary {
            guard let path = entry.dishId, bareId(path) == dishId else { continue }
            return entry.grams
        }
        return nil
    }

    private func recipeServing(_ dish: Dish) -> String {
        if RecipeMath.isFixed(cookedWeightG: dish.cookedWeightG) {
            return "whole portion"
        }
        return "100 \(MacroFormat.unitShort(isLiquid: dish.isLiquid ?? false))"
    }

    private func recipeKcal(_ dish: Dish) -> Double {
        RecipeMath.isFixed(cookedWeightG: dish.cookedWeightG) ? dish.totals.kcal : dish.per100g.kcal
    }

    private func isPickedFood(_ food: Food) -> Bool {
        guard let id = food.id else { return false }
        return cart.contains { $0.id == "food.lib.\(id)" }
    }

    private func isPickedRecipe(_ dish: Dish) -> Bool {
        cart.contains { $0.id == "dish.\(dish.id ?? dish.name)" }
    }

    private func toggleFood(_ food: Food) {
        guard let foodId = food.id else { return }
        let selected = SelectedFood(
            ownLibrary: food,
            foodId: foodId,
            defaultServingG: food.defaultServingG,
            lastLoggedGrams: lastUsedGrams(foodId: foodId)
        )
        toggle(.food(selected))
    }

    private func toggleRecipe(_ dish: Dish) {
        let lastUsed = dish.id.flatMap { lastUsedGrams(dishId: $0) }
        toggle(.recipe(dish, lastUsedGrams: lastUsed))
    }

    private func isInCart(_ item: CartItem) -> Bool {
        cart.contains { $0.id == item.id }
    }

    private func toggleSessionItem(_ item: CartItem) {
        toggle(item)
    }

    private func pickedFirst<T>(_ items: [T], isPicked: (T) -> Bool) -> [T] {
        let picked = items.filter(isPicked)
        guard !picked.isEmpty else { return items }
        return picked + items.filter { !isPicked($0) }
    }

    private func toggle(_ item: CartItem) {
        cartInteractionToken += 1
        withAnimation(AppMotion.ease(duration: AppMotion.Duration.segmentedThumb)) {
            if let index = cart.firstIndex(where: { $0.id == item.id }) {
                cart.remove(at: index)
            } else {
                cart.append(item)
            }
        }
    }

    private func handleTabChange(_ next: AddCartTab) {
        guard next != tab else { return }
        withAnimation(AppMotion.ease(duration: AppMotion.Duration.segmentedThumb)) {
            tab = next
            query = ""
        }
    }

    private var warmTargets: [URL] {
        FoodImagePrefetcher.imageURLs(from: recentProducts + restProducts.prefix(Self.warmCap))
    }

    private func warmProductImages() {
        let urls = warmTargets
        guard !urls.isEmpty else { return }
        prefetcher.prefetch(urls: urls)
    }

    private func dismissKeyboard() {
        searchFocused = false
        UIApplication.shared.sendAction(
            #selector(UIResponder.resignFirstResponder),
            to: nil,
            from: nil,
            for: nil
        )
    }

    private func handleScanTap() {
        pushAfterKeyboardDismiss(.scan)
    }

    private func handleSearchDbTap() {
        pushAfterKeyboardDismiss(.searchDB(seed: query))
    }

    private func handleCustomTap() {
        let prefill = query.trimmingCharacters(in: .whitespacesAndNewlines)
        pushAfterKeyboardDismiss(.custom(prefillName: prefill.isEmpty ? nil : prefill))
    }

    private func pushAfterKeyboardDismiss(_ destination: AddSheetRoute) {
        guard searchFocused else {
            route.append(destination)
            return
        }
        dismissKeyboard()
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(180))
            route.append(destination)
        }
    }

    private func handleCreateRecipe() {
        searchFocused = false
        recipeBuilderSeed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        recipeBuilderOpen = true
    }

    private func handleCommitBarTap() {
        searchFocused = false
        if cart.count == 1, let only = cart.first {
            if only.isFixedRecipe {
                onCommitFixedRecipe(only)
            } else {
                route.append(.amountOne(only))
            }
        } else {
            route.append(.amounts(cart))
        }
    }
}
