import CaloriestShared
import OSLog
import SwiftUI

struct MealRow: View {

    private static let logger = Logger(subsystem: "com.caloriest.app", category: "Diary.Delete")

    private static let deleteActionWidth: CGFloat = 80
    private static let revealThreshold: CGFloat = 56
    private static let closedRubberBandFactor: CGFloat = 0.25

    let entry: DiaryEntry
    let uid: String

    @Environment(DiaryDeletionCoordinator.self) private var coordinator

    @State private var dragTranslation: CGFloat = 0
    @State private var isRevealed: Bool = false

    private let repo = DiaryRepository()

    var body: some View {
        ZStack(alignment: .trailing) {
            deleteActionBackground
            rowContent
                .background(AppColor.bgElevated)
                .offset(x: visibleOffset)
                .gesture(swipeGesture)
        }
        .clipped()
    }

    private var rowContent: some View {
        HStack(alignment: .center, spacing: 10) {
            FoodThumb(foodId: entry.foodId, name: entry.name)
            VStack(alignment: .leading, spacing: 1) {
                Text(entry.name ?? "Untitled food")
                    .font(.system(size: 15, weight: .semibold, design: .default))
                    .kerning(-0.24)
                    .foregroundStyle(AppColor.textPrimary)
                    .lineLimit(1)
                    .truncationMode(.tail)
                Text(macroSubtitle)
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

    private var deleteActionBackground: some View {
        Button {
            handleDelete()
        } label: {
            VStack(spacing: 4) {
                TrashIcon(size: 18, color: AppColor.textOnAccent)
                Text("Delete")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(AppColor.textOnAccent)
            }
            .frame(width: Self.deleteActionWidth)
            .frame(maxHeight: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .background(AppColor.destructive)
        .accessibilityLabel("Delete \(entry.name ?? "item")")
        .offset(x: Self.deleteActionWidth + visibleOffset)
    }

    private var visibleOffset: CGFloat {
        let base: CGFloat = isRevealed ? -Self.deleteActionWidth : 0
        let combined = base + dragTranslation
        if combined > 0 {
            return combined * Self.closedRubberBandFactor
        }
        return max(combined, -Self.deleteActionWidth)
    }

    private var swipeGesture: some Gesture {
        DragGesture(minimumDistance: 12, coordinateSpace: .local)
            .onChanged { value in
                let dx = value.translation.width
                let dy = value.translation.height
                guard abs(dx) > abs(dy) else { return }
                dragTranslation = dx
            }
            .onEnded { value in
                let dx = value.translation.width
                let dy = value.translation.height
                guard abs(dx) > abs(dy) else {
                    snapBack()
                    return
                }
                handleDragEnd(dx: dx)
            }
    }

    private func handleDragEnd(dx: CGFloat) {
        if isRevealed {
            if dx > Self.revealThreshold {
                snapBack()
            } else {
                snapToRevealed()
            }
            return
        }
        if dx < -Self.revealThreshold {
            snapToRevealed()
        } else {
            snapBack()
        }
    }

    private func snapBack() {
        withAnimation(AppMotion.standard(duration: AppMotion.Duration.disclosureGrid)) {
            dragTranslation = 0
            isRevealed = false
        }
    }

    private func snapToRevealed() {
        withAnimation(AppMotion.standard(duration: AppMotion.Duration.disclosureGrid)) {
            dragTranslation = 0
            isRevealed = true
        }
    }

    private var macroSubtitle: String {
        let macros = entry.cachedMacros
        let proteinPart = "\(Int(macros.p.rounded()))P"
        let fatPart = "\(Int(macros.f.rounded()))F"
        let carbsPart = "\(Int(macros.c.rounded()))C"
        return "\(proteinPart) · \(fatPart) · \(carbsPart)"
    }

    private var kcalTrailing: some View {
        HStack(alignment: .firstTextBaseline, spacing: 2) {
            Text(kcalValueText)
                .font(.system(size: 16, weight: .bold, design: .rounded).monospacedDigit())
                .kerning(-0.4)
                .foregroundStyle(AppColor.textPrimary)
            Text("kcal")
                .font(.system(size: 10, weight: .medium, design: .default))
                .foregroundStyle(AppColor.textSecondary)
        }
    }

    private var kcalValueText: String {
        String(Int(entry.cachedMacros.kcal.rounded()))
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
        coordinator.scheduleDeletion(
            of: entry,
            foodName: entry.name ?? "",
            repo: repo,
            uid: uid,
            window: window
        )
    }
}
