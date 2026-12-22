import SwiftUI

struct OnlineSearchScreen: View {

    private static let focusAfterPush: Duration = .milliseconds(520)

    @Bindable var engine: FoodSearchEngine
    let client: FoodSearchClientProtocol
    let resolvingSlug: String?
    let pickFailure: RemotePickFailure?
    var isOwnProduct: (FoodSearchHit) -> Bool = { _ in false }
    let onBack: () -> Void
    let onCreateProduct: (ProductPrefill) -> Void
    let onPick: (FoodSearchHit) -> Void
    let onPickEstimate: (SelectedFood) -> Void

    @State private var prefetcher = FoodImagePrefetcher()
    @State private var skeletonVisible = false
    @FocusState private var searchFocused: Bool

    var body: some View {
        VStack(spacing: 0) {
            SheetHeader(title: String(localized: "Search online"), leading: .back(onTap: goBack))
            searchField
                .padding(.horizontal, 16)
                .padding(.top, 8)
                .padding(.bottom, 12)
            ScrollView {
                content
                    .padding(.horizontal, 16)
                    .padding(.top, 4)
                    .padding(.bottom, 28)
                    .animation(AppMotion.ease(duration: AppMotion.Duration.toastIn), value: phase)
                    .animation(AppMotion.ease(duration: AppMotion.Duration.geminiPhase), value: engine.aiState)
            }
            .scrollDismissesKeyboard(.interactively)
            .scrollIndicators(.hidden)
            .safeAreaInset(edge: .bottom) {
                KeyboardDismissButton(visible: searchFocused) { searchFocused = false }
            }
        }
        .background(
            SheetBackground()
                .ignoresSafeArea()
                .contentShape(Rectangle())
                .onTapGesture { searchFocused = false }
        )
        .toolbar(.hidden, for: .navigationBar)
        .onAppear {
            skeletonVisible = engine.loading
            engine.runSeededSearch(client: client)
        }
        .task { await focusEmptyField() }
        .task(id: engine.loading) { await updateSkeleton() }
        .onChange(of: engine.results) { _, hits in
            prefetcher.prefetch(urls: FoodImagePrefetcher.imageURLs(from: hits))
        }
        .onDisappear {
            prefetcher.stop()
        }
    }

    private var searchField: some View {
        HStack(spacing: 6) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 18, weight: .medium))
                .foregroundStyle(AppColor.textSecondary)
            TextField("Product name", text: $engine.typed)
                .font(AppFont.body)
                .kerning(-0.43)
                .foregroundStyle(AppColor.textPrimary)
                .submitLabel(.search)
                .focused($searchFocused)
                .autocorrectionDisabled()
                .onSubmit { engine.runSearch(client: client) }
            if !engine.typed.isEmpty {
                Button(action: clearTyped) {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 17))
                        .foregroundStyle(AppColor.textTertiary)
                        .frame(width: 32, height: 40)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.leading, 11)
        .padding(.trailing, 4)
        .frame(minHeight: 40)
        .background(
            RoundedRectangle(cornerRadius: Radius.searchRow, style: .continuous)
                .fill(AppColor.bgTint)
        )
    }

    @ViewBuilder
    private var content: some View {
        if engine.searched {
            VStack(alignment: .leading, spacing: 12) {
                if let pickFailure {
                    OnlineSearchNotice(title: "Couldn't open this product", message: Text(pickFailure.message)) {
                        onPick(pickFailure.hit)
                    }
                    .transition(.opacity)
                }
                GeminiSuggestionSection(
                    state: engine.aiState,
                    onSelect: onPickEstimate,
                    onAsk: { engine.runAILookup(client: client) },
                    onCancel: engine.cancelAILookup
                )
                shops
            }
        } else {
            ContentUnavailableView(
                "Search online",
                systemImage: "globe",
                description: Text("Type a name, then tap the search key.")
            )
            .padding(.top, 40)
        }
    }

    @ViewBuilder
    private var shops: some View {
        if skeletonVisible, engine.loading {
            VStack(alignment: .leading, spacing: 8) {
                shopsHeader
                OnlineSearchSkeleton()
            }
            .transition(.opacity)
        } else if engine.loading {
            EmptyView()
        } else if let error = engine.searchError {
            OnlineSearchNotice(title: "Couldn't load results", message: Text(error.message), onRetry: retry)
                .transition(.opacity)
        } else if engine.results.isEmpty {
            nothingFound
                .transition(.opacity)
        } else {
            VStack(alignment: .leading, spacing: 8) {
                shopsHeader
                if engine.partial {
                    OnlineSearchNotice(
                        title: "One shop didn't answer",
                        message: Text("Some products may be missing."),
                        onRetry: retry
                    )
                }
                resultList
            }
            .transition(.opacity)
        }
    }

    private var shopsHeader: some View {
        Text("Shops")
            .font(AppFont.eyebrow)
            .kerning(0.3)
            .textCase(.uppercase)
            .foregroundStyle(AppColor.textSecondary)
            .padding(.horizontal, 4)
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var resultList: some View {
        GlassSurface(radius: Radius.listGroupCard, padding: 0) {
            LazyVStack(spacing: 0) {
                ForEach(Array(engine.results.enumerated()), id: \.element) { index, hit in
                    row(hit)
                        .hairlineBelow(index < engine.results.count - 1)
                }
            }
        }
    }

    private func row(_ hit: FoodSearchHit) -> some View {
        let isLiquid = hit.isLiquid ?? false
        return FoodRowDisplay(
            name: hit.name,
            details: ProductFacts.joined(hit.brand, ProductFacts.pack(hit.packageG, isLiquid: isLiquid)),
            kcalPer100g: hit.kcal100,
            isLiquid: isLiquid,
            imageURL: hit.imageURL,
            isOwnProduct: isOwnProduct(hit),
            resolving: resolvingSlug == hit.slug
        ) {
            pick(hit)
        }
        .contextMenuLiftShape()
        .contextMenu {
            NutritionBasisMenuPicker(portionGrams: hit.defaultServingG, isLiquid: isLiquid)
            Button {
                pick(hit)
            } label: {
                Label("Add", systemImage: "plus")
            }
        } preview: {
            RemoteHitPreview(hit: hit, client: client)
        }
    }

    private var nothingFound: some View {
        AddEmptyStateView(
            title: String(localized: "Nothing found in the shops"),
            message: engine.partial
                ? String(localized: "One shop didn't answer, so the product may still be there.")
                : String(localized: "Try other words, or create the product yourself."),
            topAnchored: true,
            systemImage: nil
        ) {
            if engine.partial {
                ActionChip(label: String(localized: "Try again"), tint: AppColor.accentSystem, onTap: retry) {
                    chipIcon("arrow.clockwise", tint: AppColor.accentSystem)
                }
            }
            ActionChip(label: String(localized: "Create product"), tint: AppColor.accentCarbs, onTap: createTyped) {
                chipIcon("pencil", tint: AppColor.accentCarbs)
            }
        }
    }

    private func chipIcon(_ name: String, tint: Color) -> some View {
        Image(systemName: name)
            .font(.system(size: 18, weight: .medium))
            .foregroundStyle(tint)
    }

    private var phase: [AnyHashable] {
        [
            engine.searched,
            engine.loading,
            skeletonVisible,
            engine.results.count,
            engine.partial,
            engine.searchError?.message,
            pickFailure?.message
        ]
    }

    private func focusEmptyField() async {
        guard !engine.searched, (try? await Task.sleep(for: Self.focusAfterPush)) != nil else { return }
        searchFocused = !engine.searched
    }

    private func updateSkeleton() async {
        guard engine.loading else {
            skeletonVisible = false
            return
        }
        guard !skeletonVisible else { return }
        try? await Task.sleep(for: .seconds(AppMotion.Duration.searchDebounce))
        guard !Task.isCancelled else { return }
        skeletonVisible = true
    }

    private func retry() {
        engine.retrySearch(client: client)
    }

    private func pick(_ hit: FoodSearchHit) {
        guard resolvingSlug == nil else { return }
        searchFocused = false
        onPick(hit)
    }

    private func clearTyped() {
        engine.clear()
        searchFocused = true
    }

    private func createTyped() {
        searchFocused = false
        onCreateProduct(ProductPrefill(name: engine.committedQuery))
    }

    private func goBack() {
        searchFocused = false
        onBack()
    }
}
