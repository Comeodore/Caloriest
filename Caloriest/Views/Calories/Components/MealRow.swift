import CaloriestShared
import OSLog
import SwiftUI

struct MealRow: View {

    private static let logger: Logger = .caloriest(.diaryDelete)

    let entry: DiaryEntry
    let uid: String
    let dishes: [Dish]
    let onEdit: (DiaryEntry) -> Void

    @Environment(DiaryDeletionCoordinator.self) private var coordinator

    @State private var dragTranslation: CGFloat = 0
    @State private var isRevealed: Bool = false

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
                .offset(x: visibleOffset)
        }
        .clipped()
    }

    private var rowContent: some View {
        HStack(alignment: .center, spacing: 10) {
            FoodEmojiChip(emoji: entry.emoji, foodId: entry.foodId, name: entry.name)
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
                    .accessibilityIdentifier(AccessibilityID.MealSection.rowSubtitlePrefix)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            kcalTrailing
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .contentShape(Rectangle())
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
        .accessibilityLabel("Delete \(entry.name ?? "item")")
    }

    private var visibleOffset: CGFloat {
        let base: CGFloat = isRevealed ? -SwipeGeometry.reveal : 0
        return SwipeGeometry.visibleOffset(base: base, drag: dragTranslation)
    }

    private var revealWidth: CGFloat {
        SwipeGeometry.reveal(forOffset: visibleOffset)
    }

    private func handleRowTap() {
        if isRevealed {
            Self.logger.info("[Diary] MealRow.tap closing swipe meal=\(entry.meal.rawValue, privacy: .public)")
            snapBack()
            return
        }
        Self.logger
            .info("[Diary] MealRow.tap open editor id=\(entry.id ?? "—", privacy: .private) meal=\(entry.meal.rawValue, privacy: .public)")
        onEdit(entry)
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
        Self.logger.info("[Diary] MealRow.swipeSettle closed")
        withAnimation(AppMotion.standard(duration: AppMotion.Duration.swipeSettle)) {
            dragTranslation = 0
            isRevealed = false
        }
    }

    private func snapToRevealed() {
        Self.logger.info("[Diary] MealRow.swipeSettle open")
        withAnimation(AppMotion.standard(duration: AppMotion.Duration.swipeSettle)) {
            dragTranslation = 0
            isRevealed = true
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
        guard let entryId = entry.id else {
            Self.logger.fault("[Diary] MealRow.delete missing entry.id meal=\(entry.meal.rawValue, privacy: .public)")
            return
        }
        Self.logger
            .info(
                "[Diary] MealRow.delete tap id=\(entryId, privacy: .private) meal=\(entry.meal.rawValue, privacy: .public)"
            )
        let window: Duration = UITestEnvironment.isRunningUITests ? UITestEnvironment.undoWindowMs : .seconds(4)
        var resetTransaction = Transaction()
        resetTransaction.disablesAnimations = true
        withTransaction(resetTransaction) {
            isRevealed = false
            dragTranslation = 0
        }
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
