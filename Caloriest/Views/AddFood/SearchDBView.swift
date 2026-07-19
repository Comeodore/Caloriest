import OSLog
import SwiftUI

struct SearchDBView: View {

    private static let logger: Logger = .caloriest(.addFood)

    let seed: String
    @Binding var route: [AddSheetRoute]
    let onAdd: (CartItem) -> Void
    let onEnrich: (String, CartItem) -> Void

    @State private var vm = SearchViewModel()
    @State private var client: FoodSearchClientProtocol = RepositoryFactory.foodSearchClient()
    @State private var prefetcher = FoodImagePrefetcher()
    @State private var spinnerVisible = false
    @State private var resolvingSlug: String?
    @State private var noMatchMessageVisible = false
    @State private var didSeed = false
    @FocusState private var searchFocused: Bool

    var body: some View {
        VStack(spacing: 0) {
            SheetHeader(
                title: "Online search",
                leading: .back { handleBack() }
            )
            searchPill
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 12)
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    contentSection
                        .padding(.horizontal, 16)
                        .padding(.top, 4)
                        .padding(.bottom, 28)
                }
            }
            .scrollDismissesKeyboard(.interactively)
            .scrollIndicators(.hidden)
            .safeAreaInset(edge: .bottom) {
                KeyboardDismissButton(visible: searchFocused, onTap: dismissKeyboard)
            }
        }
        .background(SheetBackground().ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
        .onChange(of: vm.searchLoading) { _, loading in
            handleLoadingChange(loading)
        }
        .onChange(of: vm.remoteResults) { _, hits in
            prefetcher.prefetch(urls: FoodImagePrefetcher.imageURLs(from: hits))
        }
        .onAppear {
            guard !didSeed else { return }
            didSeed = true
            vm.typed = seed
            if !seed.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                vm.runSearch(client: client)
            }
        }
        .onDisappear {
            prefetcher.stop()
        }
    }

    private var searchPill: some View {
        HStack(spacing: 6) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 18, weight: .medium))
                .foregroundStyle(AppColor.textSecondary)
            TextField("Search online", text: $vm.typed)
                .font(AppFont.body)
                .kerning(-0.43)
                .foregroundStyle(AppColor.textPrimary)
                .submitLabel(.search)
                .focused($searchFocused)
                .autocorrectionDisabled()
                .onSubmit { handleSearchSubmit() }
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
            }
        }
        .padding(.horizontal, 11)
        .frame(height: 40)
        .background(
            RoundedRectangle(cornerRadius: Radius.searchRow, style: .continuous)
                .fill(AppColor.bgTint)
        )
    }

    private var contentSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            if vm.searched, showsAISection {
                GeminiSuggestionSection(state: vm.aiState, onSelect: handleAITap, onAsk: handleAskGemini)
                    .transition(.opacity)
            }
            results
        }
        .animation(AppMotion.ease(duration: AppMotion.Duration.toastIn), value: contentPhase)
    }

    private var contentPhase: String {
        var parts: [String] = []
        parts.append(spinnerVisible ? "spinner" : "settled")
        parts.append(vm.searched ? "searched" : "idle")
        parts.append("results=\(vm.remoteResults.count)")
        parts.append(noMatchMessageVisible ? "noMatch" : "")
        parts.append(vm.searchError == nil ? "" : "error")
        switch vm.aiState {
        case .idle: parts.append("ai=idle")
        case .gated: parts.append("ai=gated")
        case .loading: parts.append("ai=loading")
        case .loaded: parts.append("ai=loaded")
        case .notFound: parts.append("ai=notFound")
        case .rateLimited: parts.append("ai=rateLimited")
        case .failed: parts.append("ai=failed")
        }
        return parts.joined(separator: "|")
    }

    private var showsAISection: Bool {
        switch vm.aiState {
        case .gated, .loading, .loaded, .rateLimited, .notFound, .failed: true
        case .idle: false
        }
    }

    @ViewBuilder
    private var results: some View {
        if spinnerVisible {
            VStack(alignment: .leading, spacing: 8) {
                resultsHeader
                skeletonList
            }
            .transition(.opacity)
        } else if vm.searched, noMatchMessageVisible {
            noMatchState
                .transition(.opacity)
        } else if vm.searched, !vm.remoteResults.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                resultsHeader
                GlassSurface(radius: Radius.listGroupCard, padding: 0) {
                    VStack(spacing: 0) {
                        remoteResultsList
                    }
                }
            }
            .transition(.opacity)
        } else if vm.searched, vm.searchError != nil {
            errorBanner
                .transition(.opacity)
        } else if vm.searched, vm.remoteResults.isEmpty, vm.searchError == nil, !vm.searchLoading {
            onlineEmptyState
                .transition(.opacity)
        } else if !vm.searched {
            idlePrompt
        }
    }

    private var idlePrompt: some View {
        ContentUnavailableView(
            "Search online",
            systemImage: "globe",
            description: Text("Type a name, then Search.")
        )
        .frame(maxWidth: .infinity)
        .padding(.top, 40)
    }

    private var resultsHeader: some View {
        Text("Food database results")
            .font(AppFont.eyebrow)
            .kerning(0.3)
            .textCase(.uppercase)
            .foregroundStyle(AppColor.textSecondary)
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var onlineEmptyState: some View {
        VStack(alignment: .leading, spacing: 8) {
            resultsHeader
            GlassSurface(radius: Radius.listGroupCard, padding: 0) {
                sectionCaption("Nothing found in food database")
            }
        }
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

    private var remoteResultsList: some View {
        ForEach(Array(vm.remoteResults.enumerated()), id: \.element) { index, hit in
            FoodRowDisplay(
                name: hit.name,
                brand: hit.brand,
                kcalPer100g: hit.kcal100,
                servingText: "100 \(MacroFormat.unitShort(isLiquid: hit.isLiquid ?? false))",
                imageURL: hit.imageURL,
                resolving: resolvingSlug == hit.slug
            ) {
                handleRemoteTap(hit: hit)
            }
            .contextMenu {
                Button {
                    handleRemoteTap(hit: hit)
                } label: {
                    Label("Add", systemImage: "plus")
                }
            } preview: {
                RemoteHitPreview(hit: hit, client: client)
            }
            .hairlineBelow(index < vm.remoteResults.count - 1)
        }
    }

    private static let skeletonRowSpecs: [(title: CGFloat, sub: CGFloat)] = [
        (150, 90),
        (120, 70),
        (170, 100),
        (130, 80)
    ]

    private var skeletonList: some View {
        GlassSurface(radius: Radius.listGroupCard, padding: 0) {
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
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(AppColor.bgTint)
                .frame(width: 48, height: 48)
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

    private var noMatchState: some View {
        ContentUnavailableView(
            "Couldn't find that",
            systemImage: "questionmark.circle",
            description: Text("Create it as a custom product.")
        )
        .frame(maxWidth: .infinity)
        .padding(.top, 40)
    }

    private var errorBanner: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 16))
                .foregroundStyle(AppColor.accentWarn)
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

    private func handleLoadingChange(_ loading: Bool) {
        if loading {
            noMatchMessageVisible = false
            Task {
                try? await Task.sleep(for: .seconds(AppMotion.Duration.searchDebounce))
                if vm.searchLoading { spinnerVisible = true }
            }
        } else {
            spinnerVisible = false
        }
    }

    private func handleSearchSubmit() {
        let trimmed = vm.typed.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        searchFocused = false
        noMatchMessageVisible = false
        vm.runSearch(client: client)
    }

    private func handleClearTap() {
        spinnerVisible = false
        noMatchMessageVisible = false
        vm.clear()
    }

    private func handleRemoteTap(hit: FoodSearchHit) {
        if let instant = SearchViewModel.makeInstantSelectedFood(hit: hit) {
            FoodImagePipeline.bridgeCache(from: hit.imageURL, to: instant.imageURL)
            let originalId = CartItem.food(instant).id
            addAndPop(instant)
            Task { await enrich(hit: hit, instant: instant, originalId: originalId) }
            return
        }
        guard resolvingSlug == nil else { return }
        resolvingSlug = hit.slug
        noMatchMessageVisible = false
        Task {
            let selected = await vm.selectRemote(hit: hit, client: client)
            resolvingSlug = nil
            if let selected {
                FoodImagePipeline.bridgeCache(from: hit.imageURL, to: selected.imageURL)
                addAndPop(selected)
            } else {
                noMatchMessageVisible = true
            }
        }
    }

    private func enrich(hit: FoodSearchHit, instant: SelectedFood, originalId: String) async {
        do {
            guard
                let product = try await client.product(slug: hit.slug, name: hit.name, brand: hit.brand),
                product.found,
                var enriched = SearchViewModel.makeEnrichedSelectedFood(hit: hit, product: product) else { return }
            if enriched.per100g == .zero, instant.per100g != .zero {
                enriched.per100g = instant.per100g
            }
            onEnrich(originalId, .food(enriched))
            if enriched.imageURL != instant.imageURL {
                FoodImagePipeline.bridgeCache(from: instant.imageURL, to: enriched.imageURL)
            }
        } catch is CancellationError {
        } catch {
            Self.logger
                .warning(
                    "[AddFood] SearchView.enrich error slug=\(hit.slug, privacy: .public) msg=\(error.localizedDescription, privacy: .public)"
                )
        }
    }

    private func handleAskGemini() {
        vm.runAILookup(client: client)
    }

    private func handleAITap(_ food: SelectedFood) {
        addAndPop(food)
    }

    private func addAndPop(_ food: SelectedFood) {
        onAdd(.food(food))
        searchFocused = false
        popToRoot()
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

    private func handleBack() {
        searchFocused = false
        popToRoot()
    }

    private func popToRoot() {
        guard !route.isEmpty else { return }
        route.removeLast()
    }
}

private struct RemoteHitPreview: View {

    private static let logger: Logger = .caloriest(.addFood)

    let hit: FoodSearchHit
    let client: FoodSearchClientProtocol

    @State private var fetchedMacros: CachedMacros?

    var body: some View {
        FoodPreviewCard(hit: hit, macrosOverride: fetchedMacros)
            .task { await resolveMacrosIfNeeded() }
    }

    private func resolveMacrosIfNeeded() async {
        guard FoodPreviewCard.hitMacros(hit) == nil, fetchedMacros == nil else { return }
        do {
            guard
                let product = try await client.product(slug: hit.slug, name: hit.name, brand: hit.brand),
                product.found else { return }
            let macros = product.per100g.cached
            guard macros.p + macros.f + macros.c > 0 else { return }
            withAnimation(AppMotion.ease(duration: AppMotion.Duration.foodImageFade)) {
                fetchedMacros = macros
            }
        } catch is CancellationError {
        } catch {
            Self.logger
                .warning(
                    "[AddFood] RemoteHitPreview.resolveMacros error slug=\(hit.slug, privacy: .public) msg=\(error.localizedDescription, privacy: .public)"
                )
        }
    }
}
