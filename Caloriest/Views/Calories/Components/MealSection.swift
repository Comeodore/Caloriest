import CaloriestShared
import OSLog
import SwiftUI
import UIKit

struct MealSection: View {

    private static let logger: Logger = .caloriest(.diary)

    let meal: Meal
    let entries: [DiaryEntry]
    let uid: String
    let onAdd: () -> Void

    @Environment(DiaryDeletionCoordinator.self) private var coordinator

    @State private var open: Bool = true
    @State private var entriesMeasuredHeight: CGFloat = 0

    private var visibleEntries: [DiaryEntry] {
        entries.filter { entry in
            guard let id = entry.id else { return true }
            return coordinator.pending[id] == nil
        }
    }

    private var hasItems: Bool {
        !visibleEntries.isEmpty
    }

    private var totalKcal: Int {
        Int(visibleEntries.reduce(0.0) { $0 + $1.cachedMacros.kcal }.rounded())
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
                .padding(.horizontal, 4)
                .padding(.bottom, 8)
                .accessibilityIdentifier(AccessibilityID.MealSection.header)
            CaloriesCardSurface(padding: 0) {
                cardBody
            }
        }
        .padding(.top, 20)
        .padding(.horizontal, 16)
        .sensoryFeedback(.impact(weight: .light), trigger: open)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(AccessibilityID.Calories.mealSectionID(for: meal))
        .onChange(of: visibleEntries.count) { _, newCount in
            Self.logger
                .info("[Diary] MealSection.rowsChanged meal=\(meal.rawValue, privacy: .public) visible=\(newCount, privacy: .public)")
            UIAccessibility.post(notification: .layoutChanged, argument: nil)
        }
    }

    private var header: some View {
        HStack(alignment: .center, spacing: 0) {
            HStack(alignment: .center, spacing: 6) {
                Text(meal.displayName)
                    .font(AppFont.title2)
                    .kerning(0.35)
                    .foregroundStyle(AppColor.textPrimary)
                if hasItems {
                    ChevronDownIcon(size: 14, color: AppColor.textSecondary)
                        .rotationEffect(.degrees(open ? 0 : -90))
                        .animation(
                            AppMotion.ease(duration: AppMotion.Duration.chevronRotate),
                            value: open
                        )
                }
            }
            Spacer(minLength: 0)
            kcalTotal
        }
        .contentShape(Rectangle())
        .onTapGesture {
            guard hasItems else { return }
            Self.logger
                .info("[Diary] MealSection.toggle meal=\(meal.rawValue, privacy: .public) willOpen=\(!open, privacy: .public)")
            withAnimation(AppMotion.ease(duration: AppMotion.Duration.disclosureGrid)) {
                open.toggle()
            }
        }
    }

    private var kcalTotal: some View {
        KcalValueLabel(
            value: KcalFormat.plain(totalKcal),
            valueKerning: 0,
            unitFont: .system(size: 12, weight: .medium, design: .default),
            valueTransition: AnyView(
                AnimatedNumber(
                    value: Double(totalKcal),
                    font: AppFont.mealKcal,
                    color: AppColor.textPrimary
                ) { KcalFormat.plain(Int($0.rounded())) }
            )
        )
    }

    private var cardBody: some View {
        VStack(spacing: 0) {
            topAddRow
            entriesBody
        }
    }

    private var topAddRow: some View {
        HStack(alignment: .center, spacing: 0) {
            AnimatedCountLabel(
                text: itemCountOrEmpty,
                font: .system(size: 15, weight: .regular, design: .default),
                color: AppColor.textSecondary
            )
            .contentShape(Rectangle())
            .onTapGesture {
                guard hasItems else { return }
                Self.logger
                    .info("[Diary] MealSection.itemCount tap → toggle meal=\(meal.rawValue, privacy: .public)")
                withAnimation(AppMotion.ease(duration: AppMotion.Duration.disclosureGrid)) {
                    open.toggle()
                }
            }
            Spacer(minLength: 0)
            Button {
                Self.logger
                    .info("[Diary] MealSection.add tap meal=\(meal.rawValue, privacy: .public)")
                onAdd()
            } label: {
                HStack(spacing: 4) {
                    PlusCircleIcon(size: 17, color: AppColor.textLink)
                    Text("Add")
                        .font(.system(size: 15, weight: .medium, design: .default))
                        .foregroundStyle(AppColor.textLink)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier(AccessibilityID.MealSection.addButton)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 13)
        .overlay(alignment: .bottom) {
            HairlineSeparator()
                .opacity(hasItems && open ? 1 : 0)
                .animation(
                    AppMotion.ease(duration: AppMotion.Duration.sectionSeparator),
                    value: hasItems && open
                )
        }
    }

    private var itemCountOrEmpty: String {
        if !hasItems { return "No food logged." }
        return visibleEntries.count == 1 ? "1 item" : "\(visibleEntries.count) items"
    }

    private var entriesBody: some View {
        let expanded = hasItems && open
        return ZStack(alignment: .top) {
            entryRows
                .fixedSize(horizontal: false, vertical: true)
                .measuredHeight($entriesMeasuredHeight)
                .hidden()
                .accessibilityHidden(true)
            entryRows
                .opacity(expanded ? 1 : 0)
                .offset(y: expanded ? 0 : -4)
                .accessibilityHidden(!expanded)
        }
        .frame(height: collapseHeight(expanded: expanded), alignment: .top)
        .frame(maxWidth: .infinity)
        .clipped()
        .animation(AppMotion.ease(duration: AppMotion.Duration.disclosureGrid), value: open)
    }

    private func collapseHeight(expanded: Bool) -> CGFloat? {
        guard expanded else { return 0 }
        return entriesMeasuredHeight > 0 ? entriesMeasuredHeight : nil
    }

    private var entryRows: some View {
        VStack(spacing: 0) {
            ForEach(Array(visibleEntries.enumerated()), id: \.element.id) { index, entry in
                MealRow(entry: entry, uid: uid)
                    .hairlineBelow(index < visibleEntries.count - 1)
                    .accessibilityElement(children: .contain)
                    .accessibilityIdentifier(AccessibilityID.Calories.mealRowID(in: meal, at: index))
                    .transition(.collapsingRow)
            }
        }
        .animation(AppMotion.ease(duration: AppMotion.Duration.rowCollapse), value: visibleEntries.count)
    }
}
