import OSLog
import SwiftUI

struct MealRow: View {

    private struct PrefetchKey: Equatable {
        let entry: DiaryEntry
        let tick: Int
    }

    private static let logger: Logger = .caloriest(.diaryDelete)

    let entry: DiaryEntry
    let uid: String
    let dishes: [Dish]
    let onEdit: (DiaryEntry) -> Void

    @Environment(DiaryDeletionCoordinator.self) private var coordinator
    @Environment(\.diaryFoodRefreshTick) private var foodRefreshTick

    @State private var dragTranslation: CGFloat = 0
    @State private var isRevealed: Bool = false
    @State private var foodResolution: DiaryFoodResolver.Resolution = .unresolved
    @State private var pendingMenuDelete: Bool = false

    private let repo = DiaryRepository()

    var body: some View {
        ZStack(alignment: .trailing) {
            deleteAction
            rowContent
                .background(AppColor.rowSolid)
                .overlay {
                    RowSwipeRecognizer(
                        onChanged: handleSwipeChanged,
                        onEnded: handleSwipeEnded
                    )
                }
                .onTapGesture {
                    handleRowTap()
                }
                .contextMenu {
                    menuItems
                } preview: {
                    DiaryEntryPreview(entry: entry, uid: uid, resolution: $foodResolution)
                        .onAppear {
                            pendingMenuDelete = false
                        }
                        .onDisappear {
                            handleMenuDismiss()
                        }
                }
                .offset(x: visibleOffset)
        }
        .clipped()
        .task(id: prefetchKey) { await prefetchFood() }
    }

    private var rowContent: some View {
        HStack(alignment: .center, spacing: 10) {
            FoodEmojiChip(imageURL: entry.imageURL, emoji: entry.emoji)
            VStack(alignment: .leading, spacing: 1) {
                Text(entry.name ?? "Untitled food")
                    .font(AppFont.rowTitle)
                    .kerning(-0.24)
                    .foregroundStyle(AppColor.textPrimary)
                    .lineLimit(1)
                    .truncationMode(.tail)
                Text(infoSubtitle)
                    .font(.system(size: 12, weight: .regular, design: .default).monospacedDigit())
                    .foregroundStyle(AppColor.textSecondary)
                    .lineLimit(1)
                    .truncationMode(.tail)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            kcalTrailing
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .contentShape(Rectangle())
    }

    @ViewBuilder
    private var menuItems: some View {
        NutritionBasisMenuPicker(
            portionGrams: foodResolution.food?.defaultServingG,
            isLiquid: entry.isLiquid ?? false
        )
        Button {
            handleMenuEdit()
        } label: {
            Label("Edit", systemImage: "pencil")
        }
        Button(role: .destructive) {
            handleMenuDelete()
        } label: {
            Label("Delete", systemImage: "trash")
        }
    }

    private var deleteAction: some View {
        Button {
            handleDelete()
        } label: {
            VStack(spacing: 2) {
                Image(systemName: "trash")
                    .font(.system(size: 20, weight: .medium))
                    .foregroundStyle(AppColor.textOnAccent)
                Text("Delete")
                    .font(AppFont.inlineBadge)
                    .kerning(-0.08)
                    .foregroundStyle(AppColor.textOnAccent)
            }
            .frame(width: SwipeGeometry.reveal)
            .opacity(SwipeGeometry.actionContentOpacity(reveal: revealWidth))
            .frame(width: revealWidth, alignment: .trailing)
            .frame(maxHeight: .infinity)
            .background(AppColor.destructive)
            .clipped()
            .contentShape(Rectangle())
        }
        .buttonStyle(DeletePressBrightnessStyle())
    }

    private var visibleOffset: CGFloat {
        let base: CGFloat = isRevealed ? -SwipeGeometry.reveal : 0
        return SwipeGeometry.visibleOffset(base: base, drag: dragTranslation)
    }

    private var revealWidth: CGFloat {
        SwipeGeometry.reveal(forOffset: visibleOffset)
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
        foodResolution = .resolved(foodIdPath: foodId, food: food)
    }

    private func handleRowTap() {
        if isRevealed {
            snapBack()
            return
        }
        onEdit(entry)
    }

    private func handleMenuEdit() {
        resetSwipe()
        onEdit(entry)
    }

    private func handleMenuDelete() {
        pendingMenuDelete = true
    }

    private func handleMenuDismiss() {
        guard pendingMenuDelete else { return }
        pendingMenuDelete = false
        handleDelete()
    }

    private func handleSwipeChanged(_ translationX: CGFloat) {
        dragTranslation = translationX
    }

    private func handleSwipeEnded(translationX: CGFloat, velocityX: CGFloat) {
        handleDragEnd(dx: translationX)
    }

    private func handleDragEnd(dx: CGFloat) {
        let base: CGFloat = isRevealed ? -SwipeGeometry.reveal : 0
        let settledOffset = SwipeGeometry.visibleOffset(base: base, drag: dx)
        if SwipeGeometry.settlesOpen(drag: settledOffset) {
            snapToRevealed()
        } else {
            snapBack()
        }
    }

    private func snapBack() {
        withAnimation(AppMotion.standard(duration: AppMotion.Duration.swipeSettle)) {
            dragTranslation = 0
            isRevealed = false
        }
    }

    private func snapToRevealed() {
        withAnimation(AppMotion.standard(duration: AppMotion.Duration.swipeSettle)) {
            dragTranslation = 0
            isRevealed = true
        }
    }

    private func resetSwipe() {
        var transaction = Transaction()
        transaction.disablesAnimations = true
        withTransaction(transaction) {
            isRevealed = false
            dragTranslation = 0
        }
    }

    private var infoSubtitle: String {
        if isFixedRecipeEntry {
            return "1 portion"
        }
        let weight = "\(MacroFormat.grams(entry.grams)) \(MacroFormat.unitShort(isLiquid: entry.isLiquid ?? false))"
        if let brand = entry.brand?.trimmingCharacters(in: .whitespacesAndNewlines), !brand.isEmpty {
            return "\(brand) · \(weight)"
        }
        return weight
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
        resetSwipe()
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
