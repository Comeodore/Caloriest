import CaloriestShared
import FirebaseFirestore
import OSLog
import SwiftUI

struct SearchView: View {

    private static let logger: Logger = .caloriest(.addFood)

    let meal: Meal
    let uid: String
    @Binding var route: [AddSheetRoute]
    let libraryFoods: [Food]
    let favoriteFoods: [Food]
    let recentDiary: [DiaryEntry]
    let onCancel: () -> Void

    @State private var vm = SearchViewModel()
    @State private var client: FoodSearchClientProtocol = RepositoryFactory.foodSearchClient()
    @State private var spinnerVisible = false
    @State private var resolvingSlug: String?
    @State private var noMatchMessageVisible = false
    @State private var localTabsSettled = false
    @FocusState private var searchFocused: Bool

    var body: some View {
        VStack(spacing: 0) {
            AddFoodSheetHeader(
                title: "Add to \(meal.displayName)",
                leading: .cancel(onTap: onCancel),
                doneEnabled: true,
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
        .background(SheetBackground().ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
        .onChange(of: vm.searchLoading) { _, loading in
            handleLoadingChange(loading)
        }
        .task(id: localTabsEmpty) {
            await runLocalTabsGrace()
        }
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

    private var localTabsEmpty: Bool {
        libraryFoods.isEmpty && favoriteFoods.isEmpty && recentDiary.isEmpty
    }

    private var showsLocalSkeleton: Bool {
        !localTabsSettled && localTabsEmpty
    }

    private var searchRow: some View {
        HStack(spacing: 6) {
            MagnifyingGlassIcon(size: 18, color: AppColor.textSecondary)
            TextField("Search products", text: $vm.typed)
                .font(AppFont.body)
                .kerning(-0.43)
                .foregroundStyle(AppColor.textPrimary)
                .submitLabel(.search)
                .focused($searchFocused)
                .onSubmit { handleSearchSubmit() }
                .accessibilityLabel("Search products")
                .accessibilityIdentifier(AccessibilityID.AddFoodSheet.Search.field)
            if !vm.typed.isEmpty {
                Button {
                    handleClearTap()
                } label: {
                    XmarkCircleFillIcon(size: 17, color: AppColor.textTertiary)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Clear search text")
                .accessibilityIdentifier(AccessibilityID.AddFoodSheet.Search.clearButton)
            }
        }
        .padding(.horizontal, 10)
        .frame(height: 40)
        .background(
            RoundedRectangle(cornerRadius: Radius.searchRow, style: .continuous)
                .fill(AppColor.bgTint)
        )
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

    private var contentSection: some View {
        tabContent
            .id(vm.tab)
            .transition(.opacity)
            .animation(AppMotion.ease(duration: 0.2), value: vm.tab)
    }

    @ViewBuilder
    private var tabContent: some View {
        switch vm.tab {
        case .library: libraryTab
        case .recent: recentTab
        case .favorites: favoritesTab
        }
    }

    private var libraryTab: some View {
        VStack(spacing: 12) {
            if vm.searched, showsAISection {
                GeminiSuggestionSection(state: vm.aiState, onSelect: handleAITap)
                    .transition(.opacity)
            }
            libraryTabContent
        }
        .animation(AppMotion.ease(duration: 0.2), value: spinnerVisible)
        .animation(AppMotion.ease(duration: 0.2), value: vm.remoteResults)
        .animation(AppMotion.ease(duration: 0.2), value: vm.aiState)
    }

    private var showsAISection: Bool {
        switch vm.aiState {
        case .loading, .loaded, .rateLimited, .notFound, .failed: true
        case .idle: false
        }
    }

    @ViewBuilder
    private var libraryTabContent: some View {
        if spinnerVisible {
            searchSpinner
                .transition(.opacity)
        } else if vm.searched, noMatchMessageVisible {
            noMatchState
                .transition(.opacity)
        } else if vm.searched, !vm.remoteResults.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                databaseResultsHeader
                cardContainer {
                    remoteResultsList
                }
                .accessibilityElement(children: .contain)
                .accessibilityIdentifier(AccessibilityID.AddFoodSheet.Search.resultsList)
            }
            .transition(.opacity)
        } else if vm.searched, vm.searchError != nil {
            errorBanner
                .transition(.opacity)
        } else if vm.searched, vm.remoteResults.isEmpty, vm.searchError == nil, !vm.searchLoading {
            ContentUnavailableView.search(text: vm.committedQuery)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 32)
                .transition(.opacity)
        } else if showsLocalSkeleton {
            localTabsSkeleton
                .transition(.opacity)
        } else if libraryFoods.isEmpty {
            ContentUnavailableView(
                "No foods yet",
                systemImage: "book.closed",
                description: Text("Search products or use Quick Add.")
            )
            .frame(maxWidth: .infinity)
            .padding(.vertical, 32)
            .accessibilityIdentifier(AccessibilityID.AddFoodSheet.Search.emptyState)
        } else {
            cardContainer {
                libraryList
            }
        }
    }

    private var searchSpinner: some View {
        ProgressView()
            .progressViewStyle(.circular)
            .tint(AppColor.textSecondary)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 48)
    }

    @ViewBuilder
    private var recentTab: some View {
        let derived = derivedRecent()
        if showsLocalSkeleton {
            localTabsSkeleton
                .transition(.opacity)
        } else if derived.isEmpty {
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
                        kcalPer100g: entry.kcalDisplay,
                        servingText: "100 \(MacroFormat.unitShort(isLiquid: entry.entry.isLiquid ?? false))",
                        foodId: entry.entry.foodId,
                        emoji: entry.entry.emoji
                    ) {
                        handleRecentTap(entry: entry.entry)
                    }
                    .hairlineBelow(index < derived.count - 1)
                }
            }
        }
    }

    @ViewBuilder
    private var favoritesTab: some View {
        if showsLocalSkeleton {
            localTabsSkeleton
                .transition(.opacity)
        } else if favoriteFoods.isEmpty {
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
                        servingText: "100 \(MacroFormat.unitShort(isLiquid: food.isLiquid ?? false))",
                        foodId: food.id,
                        emoji: food.emoji
                    ) {
                        handleLibraryTap(food: food)
                    }
                    .hairlineBelow(index < favoriteFoods.count - 1)
                }
            }
        }
    }

    private var libraryList: some View {
        VStack(spacing: 0) {
            ForEach(Array(libraryFoods.enumerated()), id: \.element.id) { index, food in
                FoodRowDisplay(
                    name: food.name,
                    brand: food.brand,
                    kcalPer100g: food.per100g.kcal,
                    servingText: "100 \(MacroFormat.unitShort(isLiquid: food.isLiquid ?? false))",
                    foodId: food.id,
                    emoji: food.emoji
                ) {
                    handleLibraryTap(food: food)
                }
                .hairlineBelow(index < libraryFoods.count - 1)
                .accessibilityIdentifier(AccessibilityID.AddFoodSheet.Search.libraryRowID(at: index))
            }
        }
    }

    private var databaseResultsHeader: some View {
        Text("Results from food database")
            .font(AppFont.eyebrow)
            .kerning(0.3)
            .textCase(.uppercase)
            .foregroundStyle(AppColor.textSecondary)
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var remoteResultsList: some View {
        ForEach(Array(vm.remoteResults.enumerated()), id: \.element) { index, hit in
            FoodRowDisplay(
                name: hit.name,
                brand: hit.brand,
                kcalPer100g: hit.kcal100,
                servingText: "100 \(MacroFormat.unitShort(isLiquid: hit.isLiquid ?? false))",
                foodId: hit.id
            ) {
                handleRemoteTap(hit: hit)
            }
            .hairlineBelow(index < vm.remoteResults.count - 1)
        }
    }

    private var noMatchState: some View {
        ContentUnavailableView(
            "Couldn't find that",
            systemImage: "questionmark.circle",
            description: Text("No match for «\(vm.committedQuery)». Add it manually with Quick Add.")
        )
        .frame(maxWidth: .infinity)
        .padding(.vertical, 32)
    }

    private var errorBanner: some View {
        HStack(alignment: .top, spacing: 10) {
            ExclamationTriangleIcon(size: 16, color: AppColor.accentWarn)
            VStack(alignment: .leading, spacing: 4) {
                Text("Couldn't load results")
                    .font(AppFont.rowTitle)
                    .foregroundStyle(AppColor.textPrimary)
                if let message = vm.searchError?.message {
                    Text(message)
                        .font(AppFont.footnote)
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

    private func cardContainer(@ViewBuilder content: @escaping () -> some View) -> some View {
        GlassSurface(radius: Radius.card, padding: 0, alignment: .center, content: content)
    }

    private static let skeletonRowSpecs: [(title: CGFloat, sub: CGFloat)] = [
        (150, 90),
        (120, 70),
        (170, 100),
        (130, 80)
    ]

    private var localTabsSkeleton: some View {
        cardContainer {
            VStack(spacing: 0) {
                ForEach(Array(Self.skeletonRowSpecs.enumerated()), id: \.offset) { index, spec in
                    skeletonRow(titleWidth: spec.title, subWidth: spec.sub)
                        .hairlineBelow(index < Self.skeletonRowSpecs.count - 1)
                }
            }
        }
        .shimmering()
    }

    private func skeletonRow(titleWidth: CGFloat, subWidth: CGFloat) -> some View {
        HStack(alignment: .center, spacing: 10) {
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .fill(AppColor.bgTint)
                .frame(width: 36, height: 36)
            VStack(alignment: .leading, spacing: 6) {
                RoundedRectangle(cornerRadius: 4, style: .continuous)
                    .fill(AppColor.bgTint)
                    .frame(width: titleWidth, height: 12)
                RoundedRectangle(cornerRadius: 4, style: .continuous)
                    .fill(AppColor.bgTint)
                    .frame(width: subWidth, height: 10)
            }
            Spacer(minLength: 0)
            RoundedRectangle(cornerRadius: 4, style: .continuous)
                .fill(AppColor.bgTint)
                .frame(width: 40, height: 14)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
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
            guard let updatedAt = entry.updatedAt?.dateValue() else { continue }
            guard updatedAt >= cutoff else { continue }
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

    private func runLocalTabsGrace() async {
        guard !localTabsSettled else { return }
        if !localTabsEmpty {
            localTabsSettled = true
            return
        }
        if RepositoryFactory.isUITestBypassActive {
            localTabsSettled = true
            return
        }
        try? await Task.sleep(for: .milliseconds(600))
        guard !Task.isCancelled, !localTabsSettled else { return }
        Self.logger.info("[AddFood] SearchView.localTabsGrace elapsed → empty state allowed")
        withAnimation(AppMotion.ease(duration: 0.2)) {
            localTabsSettled = true
        }
    }

    private func handleLoadingChange(_ loading: Bool) {
        if loading {
            noMatchMessageVisible = false
            Task {
                try? await Task.sleep(for: .milliseconds(250))
                if vm.searchLoading { spinnerVisible = true }
            }
        } else {
            spinnerVisible = false
        }
    }

    private func handleSearchSubmit() {
        guard canSearch else { return }
        Self.logger.info("[AddFood] SearchView.search submit length=\(vm.typed.count, privacy: .public)")
        searchFocused = false
        noMatchMessageVisible = false
        vm.runSearch(client: client)
    }

    private func handleClearTap() {
        Self.logger.info("[AddFood] SearchView.clear tap")
        spinnerVisible = false
        noMatchMessageVisible = false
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
            emoji: food.emoji,
            isLiquid: food.isLiquid ?? false,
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
            emoji: entry.emoji,
            isLiquid: entry.isLiquid ?? false,
            provenance: .ownLibrary(foodId: foodId)
        )
        route.append(.portion(selected))
    }

    private func handleRemoteTap(hit: FoodSearchHit) {
        guard resolvingSlug == nil else { return }
        Self.logger.info("[AddFood] SearchView.remote tap slug=\(hit.slug, privacy: .public)")
        resolvingSlug = hit.slug
        noMatchMessageVisible = false
        Task {
            let selected = await vm.selectRemote(hit: hit, client: client)
            resolvingSlug = nil
            if let selected {
                route.append(.portion(selected))
            } else {
                noMatchMessageVisible = true
                Self.logger.info("[AddFood] SearchView.remote tap surfaced add-manually slug=\(hit.slug, privacy: .public)")
            }
        }
    }

    private func handleAITap(_ food: SelectedFood) {
        Self.logger.info("[AddFood] SearchView.ai tap name=\(food.name, privacy: .public)")
        route.append(.portion(food))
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
