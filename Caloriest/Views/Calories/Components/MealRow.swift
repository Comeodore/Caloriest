import OSLog
import SwiftUI

struct MealRow: View {

    private struct PrefetchKey: Equatable {
        let entry: DiaryEntry
        let tick: Int
    }

    static let sideInset: CGFloat = 12

    private static let logger: Logger = .caloriest(.diaryDelete)

    let entry: DiaryEntry
    let uid: String
    let dishes: [Dish]
    let onEdit: (DiaryEntry) -> Void

    @Environment(DiaryDeletionCoordinator.self) private var coordinator
    @Environment(\.diaryFoodRefreshTick) private var foodRefreshTick

    @State private var swipe = RowSwipe()
    @State private var taps: Int = 0
    @State private var foodResolution: DiaryFoodResolver.Resolution = .unresolved
    @State private var previewBasis: NutritionBasis = .eaten

    private let repo = DiaryRepository()

    var body: some View {
        rowContent
            .background(AppColor.bgElevated)
            .tapHighlight(taps: taps)
            .onTapGesture {
                $swipe.tap {
                    taps += 1
                    onEdit(entry)
                }
            }
            .contextMenuLiftShape()
            .contextMenu {
                menuItems
            } preview: {
                DiaryEntryPreview(
                    entry: entry,
                    uid: uid,
                    eatenLabel: amountLabel,
                    basis: $previewBasis,
                    resolution: $foodResolution
                )
            }
            .swipeToDelete($swipe, onDelete: handleDelete)
            .task(id: prefetchKey) { await prefetchFood() }
    }

    private var rowContent: some View {
        HStack(alignment: .center, spacing: 10) {
            PhotoChip(imageURL: entry.imageURL)
            VStack(alignment: .leading, spacing: 1) {
                Text(entry.name ?? String(localized: "Untitled food"))
                    .font(AppFont.rowTitle)
                    .kerning(-0.24)
                    .foregroundStyle(AppColor.textPrimary)
                    .lineLimit(2)
                    .truncationMode(.tail)
                BrandedAmountLine(brand: entry.brand, amount: amountLabel)
            }
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            kcalTrailing
        }
        .photoRowHeight()
        .padding(.horizontal, Self.sideInset)
        .padding(.vertical, 8)
        .contentShape(Rectangle())
    }

    @ViewBuilder
    private var menuItems: some View {
        EntryBasisMenuPicker(
            basis: $previewBasis,
            eatenGrams: entry.grams,
            eatenLabel: amountLabel,
            portionGrams: foodResolution.food?.defaultServingG,
            isLiquid: entry.isLiquid ?? false
        )
        Button {
            handleMenuEdit()
        } label: {
            Label("Edit", systemImage: "pencil")
        }
    }

    private var prefetchKey: PrefetchKey {
        PrefetchKey(entry: entry, tick: foodRefreshTick)
    }

    private func prefetchFood() async {
        guard let foodId = entry.foodId, !foodId.isEmpty else { return }
        if case .resolved = foodResolution {
            foodResolution = .unresolved
        }
        guard case let .resolved(food) = await DiaryFoodResolver.resolve(foodIdPath: foodId, uid: uid) else { return }
        foodResolution = .resolved(food)
    }

    private func handleMenuEdit() {
        $swipe.closeAtOnce()
        onEdit(entry)
    }

    private var amountLabel: String {
        isFixedRecipeEntry
            ? String(localized: "Whole recipe")
            : NutritionBasis.amountLabel(grams: entry.grams, isLiquid: entry.isLiquid ?? false)
    }

    private var isFixedRecipeEntry: Bool {
        guard let path = entry.dishId else { return false }
        let bareId = path.contains("/") ? String(path.split(separator: "/").last ?? "") : path
        guard let dish = dishes.first(where: { $0.id == bareId }) else { return false }
        return RecipeMath.isFixed(cookedWeightG: dish.cookedWeightG)
    }

    private var kcalTrailing: some View {
        KcalValueLabel(value: kcalValueText)
    }

    private var kcalValueText: String {
        KcalFormat.plain(entry.cachedMacros.kcal)
    }

    private func handleDelete() {
        guard entry.id != nil else {
            Self.logger.fault("[Diary] MealRow.delete missing entry.id meal=\(entry.meal.rawValue, privacy: .public)")
            return
        }
        let window: Duration = .seconds(4)
        withAnimation(AppMotion.ease(duration: AppMotion.Duration.rowCollapse)) {
            coordinator.scheduleDeletion(
                of: entry,
                foodName: entry.name ?? "",
                repo: repo,
                uid: uid,
                window: window
            )
        }
    }
}
