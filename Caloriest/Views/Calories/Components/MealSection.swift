import CaloriestShared
import OSLog
import SwiftUI
import UIKit

struct MealSection: View {

    private static let logger: Logger = .caloriest(.diary)

    let meal: Meal
    let entries: [DiaryEntry]
    let uid: String
    let dishes: [Dish]
    let onAdd: () -> Void
    let onEdit: (DiaryEntry) -> Void

    @Environment(DiaryDeletionCoordinator.self) private var coordinator

    @AppStorage("heroDetailsExpanded") private var detailsExpanded: Bool = false
    @State private var open: Bool = true
    @State private var rowHeights: [String: CGFloat] = [:]

    private struct DisplayRow: Identifiable {

        let entry: DiaryEntry
        let collapsed: Bool
        let visibleIndex: Int?
        let isLastVisible: Bool

        var id: String {
            entry.id ?? UUID().uuidString
        }
    }

    private func isPending(_ entry: DiaryEntry) -> Bool {
        guard let id = entry.id else { return false }
        return coordinator.pending[id] != nil
    }

    private var visibleEntries: [DiaryEntry] {
        entries.filter { !isPending($0) }
    }

    private var displayRows: [DisplayRow] {
        let lastVisibleId = visibleEntries.last?.id
        var visibleCursor = 0
        return entries.map { entry in
            let collapsed = isPending(entry)
            let visibleIndex: Int? = collapsed ? nil : visibleCursor
            if !collapsed { visibleCursor += 1 }
            return DisplayRow(
                entry: entry,
                collapsed: collapsed,
                visibleIndex: visibleIndex,
                isLastVisible: !collapsed && entry.id == lastVisibleId
            )
        }
    }

    private var hasItems: Bool {
        !visibleEntries.isEmpty
    }

    private var totalKcal: Int {
        Int(visibleEntries.reduce(0.0) { $0 + $1.cachedMacros.kcal }.rounded())
    }

    private var totalMacros: CachedMacros {
        visibleEntries.reduce(CachedMacros.zero) { $0 + $1.cachedMacros }
    }

    private var showMacros: Bool {
        detailsExpanded && hasItems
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
                    .lineLimit(1)
                    .truncationMode(.tail)
                if hasItems {
                    Image(systemName: "chevron.down")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(AppColor.textSecondary)
                        .rotationEffect(.degrees(open ? 0 : -90))
                        .animation(
                            AppMotion.ease(duration: AppMotion.Duration.chevronRotate),
                            value: open
                        )
                }
            }
            Spacer(minLength: 8)
            HStack(alignment: .center, spacing: 0) {
                macroInlineRow
                    .opacity(showMacros ? 1 : 0)
                    .accessibilityHidden(!showMacros)
                    .animation(AppMotion.ease(duration: AppMotion.Duration.sectionContentTranslate), value: showMacros)
                kcalTotal
            }
            .layoutPriority(1)
        }
        .contentShape(Rectangle())
        .onTapGesture {
            guard hasItems else { return }
            Self.logger
                .info("[Diary] MealSection.toggle meal=\(meal.rawValue, privacy: .public) willOpen=\(!open, privacy: .public)")
            withAnimation(AppMotion.ease(duration: AppMotion.Duration.rowCollapse)) {
                open.toggle()
            }
        }
    }

    private var macroInlineRow: some View {
        HStack(alignment: .center, spacing: 8) {
            MealMacroInline(name: "Protein", grams: totalMacros.p, color: AppColor.accentProtein)
            MealMacroInline(name: "Fat", grams: totalMacros.f, color: AppColor.accentFat)
            MealMacroInline(name: "Carbs", grams: totalMacros.c, color: AppColor.accentCarbs)
            Capsule()
                .fill(AppColor.separator)
                .frame(width: 1, height: 13)
                .padding(.leading, 2)
                .padding(.trailing, 8)
                .accessibilityHidden(true)
        }
        .fixedSize()
        .accessibilityElement(children: .combine)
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
                withAnimation(AppMotion.ease(duration: AppMotion.Duration.rowCollapse)) {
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
                    Image(systemName: "plus.circle")
                        .font(.system(size: 17, weight: .medium))
                        .foregroundStyle(AppColor.textLink)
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
        entryRows
            .frame(maxWidth: .infinity, alignment: .top)
            .sectionCollapse(collapsed: !(hasItems && open))
    }

    private var entryRows: some View {
        VStack(spacing: 0) {
            ForEach(displayRows) { row in
                MealRow(entry: row.entry, uid: uid, dishes: dishes, onEdit: onEdit)
                    .hairlineBelow(!row.collapsed && !row.isLastVisible)
                    .accessibilityElement(children: .contain)
                    .accessibilityIdentifier(rowIdentifier(row))
                    .accessibilityHidden(row.collapsed)
                    .collapsibleHeight(
                        collapsed: row.collapsed,
                        measuredNaturalHeight: rowHeights[row.id] ?? 0
                    ) { height in
                        rowHeights[row.id] = height
                    }
                    .transition(.collapsingRow)
            }
        }
        .animation(AppMotion.ease(duration: AppMotion.Duration.rowCollapse), value: visibleEntries.count)
    }

    private func rowIdentifier(_ row: DisplayRow) -> String {
        guard let index = row.visibleIndex else {
            return AccessibilityID.Calories.mealRowID(in: meal, at: -1)
        }
        return AccessibilityID.Calories.mealRowID(in: meal, at: index)
    }
}

private struct MealMacroInline: View {

    let name: String
    let grams: Double
    let color: Color

    var body: some View {
        HStack(alignment: .center, spacing: 4) {
            Circle()
                .fill(color)
                .frame(width: 6, height: 6)
            Text("\(Int(grams.rounded()))")
                .font(.system(size: 13, weight: .semibold, design: .rounded).monospacedDigit())
                .kerning(-0.1)
                .foregroundStyle(AppColor.textSecondary)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(name) \(Int(grams.rounded())) g")
    }
}
