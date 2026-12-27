import SwiftUI

struct RecipeDetailView: View {

    private static let photoHeight: CGFloat = 240
    private static let photoTopPadding: CGFloat = 8
    private static let titleRevealOffset: CGFloat = 40

    let dish: Dish?
    let uid: String
    let onEdit: () -> Void
    let onShare: () -> Void
    let onMissing: () -> Void

    @State private var lastKnownDish: Dish?
    @State private var titleRevealed = false
    @State private var photoFailed = false

    private var resolvedDish: Dish? {
        dish ?? lastKnownDish
    }

    private var titleRevealOffset: CGFloat {
        guard showsPhoto(resolvedDish) else { return Self.titleRevealOffset }
        return Self.photoTopPadding + Self.photoHeight + Self.titleRevealOffset
    }

    private var navigationTitleText: String {
        titleRevealed ? resolvedDish?.name ?? "" : ""
    }

    var body: some View {
        ScrollView {
            content
        }
        .scrollBounceBehavior(.basedOnSize)
        .scrollIndicators(.hidden)
        .softTopEdge()
        .modifier(ScrolledPastOffset(threshold: titleRevealOffset, onChange: setTitleRevealed))
        .background(OnbBackground().ignoresSafeArea())
        .navigationTitle(navigationTitleText)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { toolbarItems }
        .safeAreaInset(edge: .bottom) { diaryButton }
        .onAppear(perform: adoptDish)
        .task {
            if dish?.isReceived == true { await SyncScheduler.shared.refresh() }
        }
        .onChange(of: dish) { _, _ in adoptDish() }
    }

    @ViewBuilder
    private var content: some View {
        if let resolvedDish {
            VStack(alignment: .leading, spacing: 0) {
                photo(resolvedDish)
                headerBlock(resolvedDish)
                RecipeNutritionCard(dish: resolvedDish)
                    .padding(.horizontal, 16)
                    .padding(.top, 16)
                descriptionBlock(resolvedDish)
                ingredientsBlock(resolvedDish)
            }
            .padding(.bottom, 28)
        }
    }

    @ToolbarContentBuilder
    private var toolbarItems: some ToolbarContent {
        ToolbarItem(placement: .topBarTrailing) {
            Button("Share", systemImage: "square.and.arrow.up", action: onShare)
        }
        if resolvedDish?.isReceived != true {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Edit", action: onEdit)
            }
        }
    }

    @ViewBuilder
    private var diaryButton: some View {
        if let resolvedDish {
            RecipeDiaryButton(dish: resolvedDish, uid: uid)
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
        }
    }

    @ViewBuilder
    private func photo(_ dish: Dish) -> some View {
        if let url = photoURL(dish) {
            FoodImageView(
                url: url,
                inset: 0,
                radius: 0,
                variant: .hero,
                loadingFill: AppColor.bgTint
            ) {
                Color.clear
                    .onAppear { photoFailed = true }
                    .onDisappear { photoFailed = false }
            }
            .frame(maxWidth: .infinity)
            .frame(height: photoFailed ? 0 : Self.photoHeight)
            .clipShape(RoundedRectangle(cornerRadius: Radius.card, style: .continuous))
            .padding(.horizontal, 16)
            .padding(.top, photoFailed ? 0 : Self.photoTopPadding)
            .animation(AppMotion.ease(duration: AppMotion.Duration.rowCollapse), value: photoFailed)
        }
    }

    private func showsPhoto(_ dish: Dish?) -> Bool {
        photoURL(dish) != nil && !photoFailed
    }

    private func headerBlock(_ dish: Dish) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(dish.name)
                .font(AppFont.dateTitle)
                .kerning(0.36)
                .foregroundStyle(AppColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            if dish.isReceived {
                Label(origin(dish), systemImage: "person.2.fill")
                    .font(AppFont.footnote)
                    .foregroundStyle(AppColor.textSecondary)
                    .lineLimit(1)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 16)
            .padding(.top, 18)
    }

    private func origin(_ dish: Dish) -> String {
        dish.authorName.map { String(localized: "Created by \($0)") } ?? String(localized: "Shared with you")
    }

    @ViewBuilder
    private func descriptionBlock(_ dish: Dish) -> some View {
        if let text = dish.descriptionText?.trimmedNonEmpty {
            Text(text)
                .font(AppFont.body)
                .foregroundStyle(AppColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 16)
                .padding(.top, 20)
        }
    }

    private func ingredientsBlock(_ dish: Dish) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            RecipeFieldLabel(String(localized: "Ingredients"))
            GlassSurface(radius: Radius.card, padding: 0) {
                VStack(spacing: 0) {
                    ForEach(Array(dish.ingredients.enumerated()), id: \.offset) { index, ingredient in
                        RecipeDetailIngredientRow(ingredient: ingredient)
                            .hairlineBelow(index < dish.ingredients.count - 1)
                    }
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 24)
    }

    private func adoptDish() {
        guard let dish else {
            onMissing()
            return
        }
        lastKnownDish = dish
    }

    private func setTitleRevealed(_ revealed: Bool) {
        withAnimation(AppMotion.ease(duration: AppMotion.Duration.segmentedThumb)) {
            titleRevealed = revealed
        }
    }

    private func photoURL(_ dish: Dish?) -> URL? {
        guard let cleaned = dish?.imageURL?.trimmedNonEmpty else { return nil }
        return URL(string: cleaned)
    }
}

private struct ScrolledPastOffset: ViewModifier {

    let threshold: CGFloat
    let onChange: (Bool) -> Void

    func body(content: Content) -> some View {
        if #available(iOS 18.0, *) {
            content.onScrollGeometryChange(for: Bool.self) { geometry in
                geometry.contentOffset.y + geometry.contentInsets.top > threshold
            } action: { _, isPast in
                onChange(isPast)
            }
        } else {
            content
        }
    }
}

private struct RecipeDetailIngredientRow: View {

    private static let photoSize: CGFloat = 42

    let ingredient: DishIngredient

    var body: some View {
        HStack(alignment: .center, spacing: 10) {
            PhotoChip(imageURL: ingredient.imageURL, size: Self.photoSize, radius: Radius.ingredientRowChip)
            VStack(alignment: .leading, spacing: 1) {
                Text(ingredient.name)
                    .font(AppFont.rowTitle)
                    .kerning(-0.24)
                    .foregroundStyle(AppColor.textPrimary)
                    .lineLimit(2)
                    .truncationMode(.tail)
                Text(subtitle)
                    .font(AppFont.caption1.monospacedDigit())
                    .foregroundStyle(AppColor.textSecondary)
                    .lineLimit(1)
                    .truncationMode(.tail)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            KcalValueLabel(value: KcalFormat.plain(kcal))
        }
        .photoRowHeight(Self.photoSize)
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
    }

    private var subtitle: String {
        Quantity.amount(ingredient.grams, isLiquid: ingredient.isLiquid).withBrandPrefix(ingredient.brand)
    }

    private var kcal: Double {
        RecipeMath.kcal(grams: ingredient.grams, per100g: ingredient.per100g)
    }
}
