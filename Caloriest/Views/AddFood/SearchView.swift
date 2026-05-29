import CaloriestShared
import FirebaseFirestore
import OSLog
import SwiftUI

struct SearchView: View {

    let meal: Meal
    let uid: String
    @Binding var route: [AddSheetRoute]
    let onCancel: () -> Void

    var body: some View {
        SearchViewBody(meal: meal, uid: uid, route: $route, onCancel: onCancel)
    }
}

private struct SearchViewBody: View {

    private static let logger = Logger(subsystem: "com.caloriest.app", category: "AddFood")

    let meal: Meal
    let uid: String
    @Binding var route: [AddSheetRoute]
    let onCancel: () -> Void

    @State private var vm = SearchViewModel()
    @State private var client = OpenFoodFactsClient()
    @FocusState private var searchFocused: Bool
    @FirestoreQuery private var libraryFoods: [Food]
    @FirestoreQuery private var favoriteFoods: [Food]
    @FirestoreQuery private var recentDiary: [DiaryEntry]

    init(meal: Meal, uid: String, route: Binding<[AddSheetRoute]>, onCancel: @escaping () -> Void) {
        self.meal = meal
        self.uid = uid
        self._route = route
        self.onCancel = onCancel
        self._libraryFoods = FirestoreQuery(
            collectionPath: "users/\(uid)/foods",
            predicates: [.order(by: "name", descending: false)]
        )
        self._favoriteFoods = FirestoreQuery(
            collectionPath: "users/\(uid)/foods",
            predicates: [
                .whereField("isFavorite", isEqualTo: true),
                .order(by: "name", descending: false)
            ]
        )
        self._recentDiary = FirestoreQuery(
            collectionPath: "users/\(uid)/diary",
            predicates: [
                .order(by: "createdAt", descending: true),
                .limit(to: 200)
            ]
        )
    }

    var body: some View {
        VStack(spacing: 0) {
            AddFoodSheetHeader(
                title: "Add to \(meal.displayName)",
                leading: .cancel(onTap: onCancel),
                doneEnabled: false,
                onDone: handleDone
            )
            ScrollView {
                LazyVStack(spacing: 0) {
                    searchRow
                        .padding(.horizontal, 16)
                        .padding(.top, 8)
                        .padding(.bottom, 8)

                    actionChips
                        .padding(.horizontal, 16)
                        .padding(.bottom, 12)

                    AddFoodSegmented(options: SearchTab.allCases, selection: tabBinding)
                        .padding(.horizontal, 16)
                        .padding(.bottom, 12)

                    contentSection
                        .padding(.horizontal, 16)
                        .padding(.bottom, 24)
                }
            }
            .scrollDismissesKeyboard(.interactively)
            .scrollIndicators(.hidden)
        }
        .background(AppColor.bgBase)
        .toolbar(.hidden, for: .navigationBar)
        .onAppear {
            Self.logger.info("[AddFood] SearchView.appear meal=\(meal.rawValue, privacy: .public)")
        }
        .onDisappear {
            Self.logger.info("[AddFood] SearchView.disappear meal=\(meal.rawValue, privacy: .public)")
        }
    }

    private var tabBinding: Binding<SearchTab> {
        Binding(
            get: { vm.tab },
            set: { vm.onTabChange($0) }
        )
    }

    private var searchRow: some View {
        HStack(spacing: 6) {
            MagnifyingGlassIcon(size: 18, color: AppColor.textSecondary)
            TextField("Search Open Food Facts", text: $vm.typed)
                .font(.system(size: 17, weight: .regular, design: .default))
                .kerning(-0.43)
                .foregroundStyle(AppColor.textPrimary)
                .submitLabel(.search)
                .focused($searchFocused)
                .onSubmit { handleSearchSubmit() }
                .accessibilityLabel("Search Open Food Facts")
                .accessibilityIdentifier(AccessibilityID.AddFoodSheet.Search.field)
            if !vm.typed.isEmpty {
                Button {
                    handleClearTap()
                } label: {
                    XmarkCircleFillIcon(size: 17, fillColor: AppColor.textSecondary)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Clear search text")
                .accessibilityIdentifier(AccessibilityID.AddFoodSheet.Search.clearButton)
            }
            Button {
                handleSearchSubmit()
            } label: {
                Text(vm.offLoading ? "…" : "Search")
                    .font(.system(size: 13, weight: .semibold, design: .default))
                    .foregroundStyle(searchButtonForeground)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 5)
                    .background(
                        Capsule(style: .continuous)
                            .fill(searchButtonBackground)
                    )
            }
            .buttonStyle(.plain)
            .disabled(!canSearch)
            .accessibilityLabel("Run search")
            .accessibilityIdentifier(AccessibilityID.AddFoodSheet.Search.submitButton)
        }
        .padding(.horizontal, 10)
        .frame(height: 40)
        .background(
            RoundedRectangle(cornerRadius: Radius.searchRow, style: .continuous)
                .fill(AppColor.bgTint)
        )
    }

    private var searchButtonForeground: Color {
        canSearch ? AppColor.textOnAccent : AppColor.textSecondary
    }

    private var searchButtonBackground: Color {
        canSearch ? AppColor.accentSystem : AppColor.bgTintStrong
    }

    private var canSearch: Bool {
        !vm.typed.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private var actionChips: some View {
        HStack(spacing: 10) {
            ActionChip(
                label: "Scan",
                tint: AppColor.accentSystem,
                onTap: handleScanTap
            ) {
                BarcodeViewfinderIcon(size: 22, color: AppColor.accentSystem)
            }
            .accessibilityIdentifier(AccessibilityID.AddFoodSheet.Search.chipScan)
            ActionChip(
                label: "Quick",
                tint: AppColor.accentWarn,
                onTap: handleQuickTap
            ) {
                BoltFillIcon(size: 22, color: AppColor.accentWarn)
            }
            .accessibilityIdentifier(AccessibilityID.AddFoodSheet.Search.chipQuick)
        }
    }

    @ViewBuilder
    private var contentSection: some View {
        switch vm.tab {
        case .library: libraryTab
        case .recent: recentTab
        case .favorites: favoritesTab
        }
    }

    @ViewBuilder
    private var libraryTab: some View {
        if vm.offLoading {
            cardContainer {
                SearchingPlaceholder()
            }
        } else if vm.searched, !vm.offResults.isEmpty {
            cardContainer {
                offResultsList
            }
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier(AccessibilityID.AddFoodSheet.Search.resultsList)
        } else if vm.searched, vm.offError != nil {
            errorBanner
        } else if vm.searched, vm.offResults.isEmpty, vm.offError == nil {
            ContentUnavailableView.search(text: vm.committedQuery)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 32)
        } else if libraryFoods.isEmpty {
            ContentUnavailableView(
                "No foods yet",
                systemImage: "book.closed",
                description: Text("Search Open Food Facts or use Quick Add.")
            )
            .frame(maxWidth: .infinity)
            .padding(.vertical, 32)
        } else {
            cardContainer {
                libraryList
            }
        }
    }

    @ViewBuilder
    private var recentTab: some View {
        let derived = derivedRecent()
        if derived.isEmpty {
            ContentUnavailableView(
                "No recent entries",
                systemImage: "clock.arrow.circlepath",
                description: Text("Foods you log will appear here.")
            )
            .frame(maxWidth: .infinity)
            .padding(.vertical, 32)
        } else {
            cardContainer {
                ForEach(Array(derived.enumerated()), id: \.element.id) { index, entry in
                    FoodRowDisplay(
                        name: entry.displayName,
                        brand: nil,
                        kcalPer100g: entry.kcalDisplay,
                        proteinPer100g: nil,
                        foodId: entry.entry.foodId
                    ) {
                        handleRecentTap(entry: entry.entry)
                    }
                    .overlay(alignment: .bottom) {
                        if index < derived.count - 1 {
                            Rectangle()
                                .fill(AppColor.separator)
                                .frame(height: 0.5)
                        }
                    }
                }
            }
        }
    }

    @ViewBuilder
    private var favoritesTab: some View {
        if favoriteFoods.isEmpty {
            ContentUnavailableView(
                "No favorites",
                systemImage: "star",
                description: Text("Star a food to keep it here.")
            )
            .frame(maxWidth: .infinity)
            .padding(.vertical, 32)
        } else {
            cardContainer {
                ForEach(Array(favoriteFoods.enumerated()), id: \.element.id) { index, food in
                    FoodRowDisplay(
                        name: food.name,
                        brand: food.brand,
                        kcalPer100g: food.per100g.kcal,
                        proteinPer100g: food.per100g.p,
                        foodId: food.id
                    ) {
                        handleLibraryTap(food: food)
                    }
                    .overlay(alignment: .bottom) {
                        if index < favoriteFoods.count - 1 {
                            Rectangle()
                                .fill(AppColor.separator)
                                .frame(height: 0.5)
                        }
                    }
                }
            }
        }
    }

    private var libraryList: some View {
        ForEach(Array(libraryFoods.enumerated()), id: \.element.id) { index, food in
            FoodRowDisplay(
                name: food.name,
                brand: food.brand,
                kcalPer100g: food.per100g.kcal,
                proteinPer100g: food.per100g.p,
                foodId: food.id
            ) {
                handleLibraryTap(food: food)
            }
            .overlay(alignment: .bottom) {
                if index < libraryFoods.count - 1 {
                    Rectangle()
                        .fill(AppColor.separator)
                        .frame(height: 0.5)
                }
            }
        }
    }

    private var offResultsList: some View {
        ForEach(Array(vm.offResults.enumerated()), id: \.offset) { index, product in
            FoodRowDisplay(
                name: product.resolvedDisplayName(),
                brand: product.resolvedBrand(),
                kcalPer100g: product.nutriments?.energyKcal100g,
                proteinPer100g: product.nutriments?.proteins100g,
                foodId: product.code
            ) {
                handleOFFTap(product: product)
            }
            .overlay(alignment: .bottom) {
                if index < vm.offResults.count - 1 {
                    Rectangle()
                        .fill(AppColor.separator)
                        .frame(height: 0.5)
                }
            }
        }
    }

    private var errorBanner: some View {
        HStack(alignment: .top, spacing: 10) {
            ExclamationTriangleIcon(size: 16, color: AppColor.accentWarn)
            VStack(alignment: .leading, spacing: 4) {
                Text("Couldn't load results")
                    .font(.system(size: 15, weight: .semibold, design: .default))
                    .foregroundStyle(AppColor.textPrimary)
                if let message = vm.offError?.errorDescription {
                    Text(message)
                        .font(.system(size: 13, weight: .regular, design: .default))
                        .foregroundStyle(AppColor.textSecondary)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: Radius.listGroupCard, style: .continuous)
                .fill(AppColor.bgTint)
        )
    }

    private func cardContainer(@ViewBuilder content: () -> some View) -> some View {
        VStack(spacing: 0) {
            content()
        }
        .frame(maxWidth: .infinity)
        .background(cardSurface)
        .clipShape(RoundedRectangle(cornerRadius: Radius.card, style: .continuous))
        .directionalBevel(
            cornerRadius: Radius.card,
            highlight: AppColor.borderGlass,
            shadow: AppColor.borderGlassDark
        )
    }

    private var cardSurface: some View {
        ZStack {
            RoundedRectangle(cornerRadius: Radius.card, style: .continuous)
                .fill(.ultraThinMaterial)
            RoundedRectangle(cornerRadius: Radius.card, style: .continuous)
                .fill(AppColor.bgElevated)
        }
    }

    private struct RecentEntry {
        let entry: DiaryEntry
        let displayName: String
        let kcalDisplay: Double?
        var id: String {
            entry.id ?? UUID().uuidString
        }
    }

    private func derivedRecent() -> [RecentEntry] {
        let now = Date()
        let cutoff = now.addingTimeInterval(-30 * 24 * 60 * 60)
        var seen: Set<String> = []
        var aggregated: [RecentEntry] = []
        for entry in recentDiary {
            guard let createdAt = entry.createdAt?.dateValue() else { continue }
            guard createdAt >= cutoff else { continue }
            let key = entry.foodId ?? "anon:\(entry.name ?? "—")"
            guard !seen.contains(key) else { continue }
            seen.insert(key)
            let factor = entry.grams > 0 ? (100.0 / entry.grams) : 1.0
            let kcalPer100 = entry.cachedMacros.kcal * factor
            aggregated.append(RecentEntry(
                entry: entry,
                displayName: entry.name ?? "Untitled food",
                kcalDisplay: kcalPer100 > 0 ? kcalPer100 : nil
            ))
            if aggregated.count >= 30 { break }
        }
        return aggregated
    }

    private func handleSearchSubmit() {
        guard canSearch else { return }
        Self.logger.info("[AddFood] SearchView.search submit length=\(vm.typed.count, privacy: .public)")
        searchFocused = false
        vm.runSearch(client: client)
    }

    private func handleClearTap() {
        Self.logger.info("[AddFood] SearchView.clear tap")
        vm.clear()
    }

    private func handleScanTap() {
        Self.logger.info("[AddFood] SearchView.scan tap")
        route.append(.scan)
    }

    private func handleQuickTap() {
        Self.logger.info("[AddFood] SearchView.quick tap meal=\(meal.rawValue, privacy: .public)")
        route.append(.quickAdd)
    }

    private func handleLibraryTap(food: Food) {
        guard let foodId = food.id else {
            Self.logger.fault("[AddFood] SearchView.library tap missing food.id name=\(food.name, privacy: .private)")
            return
        }
        Self.logger.info("[AddFood] SearchView.library tap foodId=\(foodId, privacy: .private)")
        let selected = SelectedFood(
            name: food.name,
            brand: food.brand,
            per100g: food.per100g,
            defaultServingG: food.defaultServingG,
            provenance: .ownLibrary(foodId: foodId)
        )
        route.append(.portion(selected))
    }

    private func handleRecentTap(entry: DiaryEntry) {
        let parsedFoodId = entry.foodId.flatMap { parseFoodId($0) }
        guard let foodId = parsedFoodId else {
            Self.logger.info("[AddFood] SearchView.recent tap (no foodId reference, skipping)")
            return
        }
        Self.logger.info("[AddFood] SearchView.recent tap foodId=\(foodId, privacy: .private)")
        let factor = entry.grams > 0 ? (100.0 / entry.grams) : 1.0
        let per100g = CachedMacros(
            kcal: entry.cachedMacros.kcal * factor,
            p: entry.cachedMacros.p * factor,
            f: entry.cachedMacros.f * factor,
            c: entry.cachedMacros.c * factor
        )
        let selected = SelectedFood(
            name: entry.name ?? "Untitled food",
            brand: nil,
            per100g: per100g,
            defaultServingG: entry.grams,
            provenance: .ownLibrary(foodId: foodId)
        )
        route.append(.portion(selected))
    }

    private func handleOFFTap(product: OFFProduct) {
        let barcode = product.code ?? ""
        guard !barcode.isEmpty else {
            Self.logger.warning("[AddFood] SearchView.off tap missing barcode name=\(product.resolvedDisplayName(), privacy: .public)")
            return
        }
        guard let selected = OFFProduct.toSelectedFood(barcode: barcode, product: product) else {
            Self.logger.warning("[AddFood] SearchView.off tap rejected (no kcal data) barcode=\(barcode, privacy: .public)")
            vm.offError = .noKcalData
            return
        }
        Self.logger.info("[AddFood] SearchView.off tap barcode=\(barcode, privacy: .public)")
        route.append(.portion(selected))
    }

    private func handleDone() {
        Self.logger.info("[AddFood] SearchView.done tap")
        onCancel()
    }

    private func parseFoodId(_ raw: String) -> String? {
        if let separator = raw.lastIndex(of: "/") {
            return String(raw[raw.index(after: separator)...])
        }
        return raw.isEmpty ? nil : raw
    }
}
