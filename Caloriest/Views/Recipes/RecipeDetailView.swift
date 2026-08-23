import SwiftUI

struct RecipeDetailView: View {

    private static let heroHeight: CGFloat = 260
    private static let heroTitleRevealOffset: CGFloat = 190
    private static let plainTitleRevealOffset: CGFloat = 40

    let dish: Dish?
    let onEdit: () -> Void
    let onMissing: () -> Void

    @State private var lastKnownDish: Dish?
    @State private var titleRevealed = false

    private var resolvedDish: Dish? {
        dish ?? lastKnownDish
    }

    private var heroBleedEdges: Edge.Set {
        heroURL(resolvedDish) == nil ? [] : .top
    }

    private var titleRevealOffset: CGFloat {
        heroURL(resolvedDish) == nil ? Self.plainTitleRevealOffset : Self.heroTitleRevealOffset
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
        .ignoresSafeArea(edges: heroBleedEdges)
        .modifier(SoftTopScrollEdgeEffect())
        .modifier(ScrolledPastOffset(threshold: titleRevealOffset, onChange: setTitleRevealed))
        .background(OnbBackground().ignoresSafeArea())
        .navigationTitle(navigationTitleText)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { editToolbarItem }
        .onAppear(perform: adoptDish)
        .onChange(of: dish) { _, _ in adoptDish() }
    }

    @ViewBuilder
    private var content: some View {
        if let resolvedDish {
            VStack(alignment: .leading, spacing: 0) {
                heroPhoto(resolvedDish)
                headerBlock(resolvedDish)
                ingredientsBlock(resolvedDish)
            }
            .padding(.bottom, 28)
        }
    }

    private var editToolbarItem: some ToolbarContent {
        ToolbarItem(placement: .primaryAction) {
            Button("Edit", action: onEdit)
        }
    }

    @ViewBuilder
    private func heroPhoto(_ dish: Dish) -> some View {
        if let url = heroURL(dish) {
            FoodImageView(
                url: url,
                inset: 0,
                radius: 0,
                variant: .hero,
                loadingFill: AppColor.bgTint
            ) {
                heroFallback(dish)
            }
            .frame(maxWidth: .infinity)
            .frame(height: Self.heroHeight)
            .clipped()
        }
    }

    private func heroFallback(_ dish: Dish) -> some View {
        ZStack {
            AppColor.bgTint
            if let glyph = dish.emoji?.trimmedNonEmpty {
                Text(glyph)
                    .font(.system(size: 72))
            } else {
                Image(systemName: "fork.knife")
                    .font(.system(size: 48, weight: .medium))
                    .foregroundStyle(AppColor.accentWarn)
            }
        }
    }

    private func headerBlock(_ dish: Dish) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(dish.name)
                .font(AppFont.dateTitle)
                .kerning(0.36)
                .foregroundStyle(AppColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            Text(dish.summaryLine)
                .font(AppFont.footnote.monospacedDigit())
                .kerning(-0.08)
                .foregroundStyle(AppColor.textSecondary)
            descriptionBlock(dish)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 16)
        .padding(.top, 18)
    }

    @ViewBuilder
    private func descriptionBlock(_ dish: Dish) -> some View {
        if let text = dish.descriptionText?.trimmedNonEmpty {
            Text(text)
                .font(AppFont.body)
                .foregroundStyle(AppColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 8)
        }
    }

    private func ingredientsBlock(_ dish: Dish) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            RecipeFieldLabel("Ingredients")
            GlassSurface(radius: Radius.recipeListCard, padding: 0) {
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

    private func heroURL(_ dish: Dish?) -> URL? {
        guard let cleaned = dish?.imageURL?.trimmedNonEmpty else { return nil }
        return URL(string: cleaned)
    }
}

private struct SoftTopScrollEdgeEffect: ViewModifier {

    func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            content.scrollEdgeEffectStyle(.soft, for: .top)
        } else {
            content
        }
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

    private static let chipSize: CGFloat = 42

    let ingredient: DishIngredient

    var body: some View {
        HStack(alignment: .center, spacing: 10) {
            FoodEmojiChip.recipe(
                imageURL: ingredient.imageURL,
                emoji: ingredient.emoji,
                size: Self.chipSize,
                radius: Radius.ingredientRowChip
            )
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
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
    }

    private var subtitle: String {
        let unit = MacroFormat.unitShort(isLiquid: ingredient.isLiquid ?? false)
        return "\(MacroFormat.oneDecimal(ingredient.grams)) \(unit)".withBrandPrefix(ingredient.brand)
    }

    private var kcal: Double {
        RecipeMath.kcal(grams: ingredient.grams, per100g: ingredient.per100g)
    }
}
