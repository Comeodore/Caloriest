import CaloriestShared
import OSLog
import SwiftUI
import UIKit

struct IngredientSearchView: View {

    private static let logger: Logger = .caloriest(.ingredients)

    let uid: String
    let draft: RecipeDraftViewModel
    let seed: String
    let onBack: () -> Void
    let onScan: () -> Void
    let onPick: (Ingredient) -> Void

    @State private var vm = NewIngredientSearchViewModel()
    @State private var client: FoodSearchClientProtocol = RepositoryFactory.foodSearchClient()
    @State private var prefetcher = FoodImagePrefetcher()
    @State private var resolvingSlug: String?
    @State private var spinnerSlug: String?
    @State private var resolveErrorVisible = false
    @State private var measuredViewportHeight: CGFloat = 0
    @State private var didSeed = false
    @FocusState private var searchFocused: Bool

    private let ingredientRepository = RepositoryFactory.ingredientRepository()

    var body: some View {
        VStack(spacing: 0) {
            RecipeEditorHeader(
                title: "Search online",
                leading: .back(onTap: handleBack)
            )
            scanChip
                .padding(.horizontal, 16)
                .padding(.top, 8)
            searchField
                .padding(.horizontal, 16)
                .padding(.top, 10)
            ScrollView {
                content
            }
            .scrollBounceBehavior(.basedOnSize)
            .scrollDismissesKeyboard(.interactively)
            .scrollIndicators(.hidden)
            .onGeometryChange(for: CGFloat.self) { proxy in
                proxy.size.height
            } action: { newValue in
                handleViewportHeightChange(newValue)
            }
            .safeAreaInset(edge: .bottom) {
                KeyboardDismissButton(visible: searchFocused, onTap: dismissKeyboard)
            }
        }
        .background(tapOutsideDismissLayer)
        .toolbar(.hidden, for: .navigationBar)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(AccessibilityID.Recipes.Search.view)
        .onAppear {
            Self.logger
                .info(
                    "[Ingredients] IngredientSearch.appear draftRows=\(draft.rows.count, privacy: .public) seedLength=\(seed.count, privacy: .public)"
                )
            guard !didSeed else { return }
            didSeed = true
            let trimmed = seed.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { return }
            vm.typed = trimmed
            searchFocused = false
            resolveErrorVisible = false
            Self.logger
                .info("[Ingredients] IngredientSearch.seededAutoFire length=\(trimmed.count, privacy: .public)")
            vm.runSearch(client: client)
        }
        .onChange(of: vm.dbResults) { _, hits in
            prefetcher.prefetch(urls: FoodImagePrefetcher.imageURLs(from: hits))
        }
        .onDisappear {
            Self.logger.info("[Ingredients] IngredientSearch.disappear")
            prefetcher.stop()
        }
    }

    private var scanChip: some View {
        Button(action: handleScanTap) {
            HStack(spacing: 10) {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(AppColor.accentSystem.opacity(0.16))
                    .frame(width: 28, height: 28)
                    .overlay(
                        Image(systemName: "barcode.viewfinder")
                            .font(.system(size: 17, weight: .medium))
                            .foregroundStyle(AppColor.accentSystem)
                    )
                Text("Scan barcode")
                    .font(.system(size: 15, weight: .medium))
                    .kerning(-0.24)
                    .foregroundStyle(AppColor.textPrimary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "chevron.right")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(AppColor.textTertiary)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 11)
            .contentShape(Rectangle())
        }
        .buttonStyle(ScanChipPressStyle())
        .accessibilityLabel("Scan barcode")
        .accessibilityIdentifier(AccessibilityID.Recipes.Search.scanChip)
    }

    private var searchField: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 18, weight: .medium))
                .foregroundStyle(AppColor.textSecondary)
            TextField("Search ingredients", text: $vm.typed)
                .font(AppFont.body)
                .kerning(-0.43)
                .foregroundStyle(AppColor.textPrimary)
                .submitLabel(.search)
                .focused($searchFocused)
                .onSubmit { handleSearchSubmit() }
                .accessibilityLabel("Search ingredients")
                .accessibilityIdentifier(AccessibilityID.Recipes.Search.field)
            if !vm.typed.isEmpty {
                Button {
                    handleClearTap()
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 17))
                        .foregroundStyle(AppColor.textTertiary)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Clear search text")
                .accessibilityIdentifier(AccessibilityID.Recipes.Search.clearButton)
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
        if !vm.searched {
            emptyState(
                title: "Search online",
                sub: "Type a name and hit Search. Online results and a Gemini suggestion fill in the rest.",
                tint: AppColor.accentSystem,
                identifier: AccessibilityID.Recipes.Search.idleState
            ) {
                Image(systemName: "plus.magnifyingglass")
                    .font(.system(size: 30, weight: .medium))
                    .foregroundStyle(AppColor.accentSystem)
            }
        } else if vm.showsMiss {
            AddEmptyStateView(
                title: "Couldn't find that",
                message: "Try different words, or scan the barcode.",
                topAnchored: true
            ) {
                ActionChip(label: "Scan", tint: AppColor.accentSystem, onTap: handleScanTap) {
                    Image(systemName: "barcode.viewfinder")
                        .font(.system(size: 18, weight: .medium))
                        .foregroundStyle(AppColor.accentSystem)
                }
                .accessibilityIdentifier("recipes.search.miss.scan")
            }
            .frame(height: measuredViewportHeight > 0 ? measuredViewportHeight : nil, alignment: .top)
            .accessibilityIdentifier(AccessibilityID.Recipes.Search.missState)
            .transition(.opacity)
        } else {
            sections
                .padding(.horizontal, 16)
                .padding(.top, 4)
                .padding(.bottom, 24)
        }
    }

    private var sections: some View {
        VStack(alignment: .leading, spacing: 12) {
            if resolveErrorVisible {
                resolveErrorCaption
                    .transition(.opacity)
            }
            if showsAISection {
                GeminiSuggestionSection(
                    state: vm.aiState,
                    headerTitle: "Gemini's best match",
                    showsServing: false,
                    onSelect: handleGeminiSelect
                )
                .transition(.opacity)
                .accessibilityElement(children: .contain)
                .accessibilityIdentifier(AccessibilityID.Recipes.Search.geminiSection)
            }
            databaseContent
        }
        .padding(.top, 12)
        .animation(AppMotion.ease(duration: 0.2), value: vm.dbLoading)
        .animation(AppMotion.ease(duration: 0.2), value: vm.dbResults)
        .animation(AppMotion.ease(duration: 0.2), value: vm.aiState)
        .animation(AppMotion.ease(duration: 0.2), value: resolveErrorVisible)
    }

    private var showsAISection: Bool {
        switch vm.aiState {
        case .loading, .loaded, .rateLimited, .notFound, .failed: true
        case .idle: false
        }
    }

    @ViewBuilder
    private var databaseContent: some View {
        if vm.dbLoading {
            databaseSkeleton
                .transition(.opacity)
        } else if !vm.dbResults.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                databaseResultsHeader
                GlassSurface(radius: Radius.card, padding: 0) {
                    VStack(spacing: 0) {
                        ForEach(Array(vm.dbResults.enumerated()), id: \.element) { index, hit in
                            databaseRow(hit, index: index)
                                .hairlineBelow(index < vm.dbResults.count - 1)
                        }
                    }
                }
                .accessibilityElement(children: .contain)
                .accessibilityIdentifier(AccessibilityID.Recipes.Search.dbSection)
            }
            .transition(.opacity)
        } else if !vm.dbLoading {
            VStack(alignment: .leading, spacing: 8) {
                databaseResultsHeader
                GlassSurface(radius: Radius.card, padding: 0) {
                    sectionCaption(dbEmptyCaptionText)
                        .accessibilityIdentifier(AccessibilityID.Recipes.Search.dbEmptyCaption)
                }
            }
            .transition(.opacity)
        }
    }

    private func databaseRow(_ hit: FoodSearchHit, index: Int) -> some View {
        FoodRowDisplay(
            name: hit.name,
            brand: hit.brand,
            kcalPer100g: hit.kcal100,
            servingText: "100 \(MacroFormat.unitShort(isLiquid: hit.isLiquid ?? false))",
            imageURL: hit.imageURL
        ) {
            handleDBTap(hit)
        }
        .opacity(spinnerSlug == hit.slug ? 0.55 : 1)
        .overlay(alignment: .trailing) {
            if spinnerSlug == hit.slug {
                ProgressView()
                    .progressViewStyle(.circular)
                    .tint(AppColor.textSecondary)
                    .padding(.trailing, 12)
                    .background(AppColor.bgElevated.opacity(0.01))
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(AccessibilityID.Recipes.Search.dbRowID(at: index))
    }

    private var databaseResultsHeader: some View {
        Text("Food database results")
            .font(AppFont.eyebrow)
            .kerning(0.3)
            .textCase(.uppercase)
            .foregroundStyle(AppColor.textSecondary)
    }

    private var databaseSkeleton: some View {
        VStack(alignment: .leading, spacing: 8) {
            databaseResultsHeader
            GlassSurface(radius: Radius.card, padding: 0) {
                VStack(spacing: 0) {
                    ForEach(Array(Self.skeletonRowSpecs.enumerated()), id: \.offset) { index, spec in
                        skeletonRow(titleWidth: spec.title, subWidth: spec.sub)
                            .hairlineBelow(index < Self.skeletonRowSpecs.count - 1)
                    }
                }
            }
            .shimmering()
        }
    }

    private static let skeletonRowSpecs: [(title: CGFloat, sub: CGFloat)] = [
        (150, 90),
        (120, 70),
        (170, 100)
    ]

    private func skeletonRow(titleWidth: CGFloat, subWidth: CGFloat) -> some View {
        HStack(alignment: .center, spacing: 10) {
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .fill(AppColor.skeletonFill)
                .frame(width: 36, height: 36)
            VStack(alignment: .leading, spacing: 6) {
                RoundedRectangle(cornerRadius: 4, style: .continuous)
                    .fill(AppColor.skeletonFill)
                    .frame(width: titleWidth, height: 12)
                RoundedRectangle(cornerRadius: 4, style: .continuous)
                    .fill(AppColor.skeletonFill)
                    .frame(width: subWidth, height: 10)
            }
            Spacer(minLength: 0)
            RoundedRectangle(cornerRadius: 4, style: .continuous)
                .fill(AppColor.skeletonFill)
                .frame(width: 40, height: 14)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
    }

    private var dbEmptyCaptionText: String {
        if let message = vm.dbError?.message {
            return message
        }
        return "Nothing found in food database"
    }

    private func sectionCaption(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 13.5, weight: .regular))
            .kerning(-0.08)
            .foregroundStyle(AppColor.textSecondary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
    }

    private var resolveErrorCaption: some View {
        HStack(spacing: 8) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 15))
                .foregroundStyle(AppColor.accentWarn)
            Text("Couldn't load that ingredient. Try again.")
                .font(.system(size: 13.5, weight: .regular))
                .kerning(-0.08)
                .foregroundStyle(AppColor.textSecondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
        .background(
            RoundedRectangle(cornerRadius: Radius.recipeListCard, style: .continuous)
                .fill(AppColor.bgTint)
        )
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier(AccessibilityID.Recipes.Search.resolveError)
    }

    private func emptyState(
        title: String,
        sub: String,
        tint: Color,
        identifier: String,
        @ViewBuilder glyph: () -> some View
    ) -> some View {
        VStack(spacing: 4) {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(tint.opacity(0.14))
                .frame(width: 60, height: 60)
                .overlay(glyph())
                .padding(.bottom, 12)
            Text(title)
                .font(AppFont.headline)
                .kerning(-0.43)
                .foregroundStyle(AppColor.textPrimary)
                .multilineTextAlignment(.center)
            Text(sub)
                .font(AppFont.secondaryNote)
                .kerning(-0.08)
                .foregroundStyle(AppColor.textSecondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 240)
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 32)
        .padding(.top, 40)
        .frame(height: measuredViewportHeight > 0 ? measuredViewportHeight : nil, alignment: .top)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(identifier)
    }

    private func handleViewportHeightChange(_ newValue: CGFloat) {
        guard measuredViewportHeight != newValue else { return }
        guard measuredViewportHeight > 0 else {
            measuredViewportHeight = newValue
            return
        }
        Self.logger
            .info("[Ingredients] IngredientSearch.viewportResize height=\(Int(newValue), privacy: .public)")
        withAnimation(AppMotion.ease(duration: 0.25)) {
            measuredViewportHeight = newValue
        }
    }

    private var tapOutsideDismissLayer: some View {
        OnbBackground()
            .ignoresSafeArea()
            .contentShape(Rectangle())
            .onTapGesture {
                dismissKeyboard()
            }
    }

    private func handleSearchSubmit() {
        let trimmed = vm.typed.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        Self.logger.info("[Ingredients] IngredientSearch.submit length=\(trimmed.count, privacy: .public)")
        searchFocused = false
        resolveErrorVisible = false
        vm.runSearch(client: client)
    }

    private func handleClearTap() {
        Self.logger.info("[Ingredients] IngredientSearch.clear tap")
        resolveErrorVisible = false
        vm.clear()
    }

    private func handleScanTap() {
        Self.logger.info("[Ingredients] IngredientSearch.scanChip tap")
        dismissKeyboard()
        onScan()
    }

    private func handleDBTap(_ hit: FoodSearchHit) {
        guard resolvingSlug == nil else { return }
        Self.logger.info("[Ingredients] IngredientSearch.dbRow tap slug=\(hit.slug, privacy: .public)")
        resolvingSlug = hit.slug
        resolveErrorVisible = false
        Task {
            try? await Task.sleep(for: .milliseconds(250))
            if resolvingSlug == hit.slug { spinnerSlug = hit.slug }
        }
        Task {
            let resolved = await vm.selectDB(hit: hit, client: client)
            resolvingSlug = nil
            spinnerSlug = nil
            if let resolved {
                dismissKeyboard()
                await deliverPick(resolved)
            } else {
                resolveErrorVisible = true
                Self.logger.info("[Ingredients] IngredientSearch.dbRow resolve failed slug=\(hit.slug, privacy: .public)")
            }
        }
    }

    private func handleGeminiSelect(_ selected: SelectedFood) {
        guard resolvingSlug == nil else { return }
        let resolved = NewIngredientSearchViewModel.makeIngredient(selected: selected)
        Self.logger.info("[Ingredients] IngredientSearch.geminiRow tap name=\(resolved.name, privacy: .public)")
        resolveErrorVisible = false
        dismissKeyboard()
        Task { await deliverPick(resolved) }
    }

    private func deliverPick(_ resolved: Ingredient) async {
        if draft.row(matching: resolved.identity) != nil {
            Self.logger.info("[Ingredients] IngredientSearch.pick duplicate name=\(resolved.name, privacy: .public)")
            onPick(resolved)
            return
        }
        let ingredient = await preferHistoryDoc(over: resolved)
        Self.logger.info("[Ingredients] IngredientSearch.pick name=\(ingredient.name, privacy: .public)")
        onPick(ingredient)
    }

    private func preferHistoryDoc(over resolved: Ingredient) async -> Ingredient {
        guard resolved.id == nil, let barcode = resolved.barcode?.trimmedNonEmpty else { return resolved }
        guard let historyHit = try? await ingredientRepository.findByBarcode(barcode, uid: uid) else { return resolved }
        Self.logger
            .info(
                "[Ingredients] IngredientSearch.pick prefers history doc barcode=\(barcode, privacy: .public) ingredientId=\(historyHit.id ?? "—", privacy: .private)"
            )
        return historyHit
    }

    private func handleBack() {
        Self.logger.info("[Ingredients] IngredientSearch.back tap")
        dismissKeyboard()
        onBack()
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
}

private struct ScanChipPressStyle: ButtonStyle {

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
