import SwiftUI
import UIKit

struct MealSection: View {

    private static let addRowPadding: CGFloat = 13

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
        visibleEntries.reduce(0.0) { $0 + $1.cachedMacros.kcal }.wholeNumber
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
            CaloriesCardSurface(padding: 0) {
                cardBody
            }
        }
        .padding(.top, 20)
        .padding(.horizontal, 16)
    }

    private var header: some View {
        ViewThatFits(in: .horizontal) {
            headerRow(showsMacros: showMacros) {
                title.fixedSize()
            }
            VStack(alignment: .leading, spacing: 4) {
                headerRow(showsMacros: false) {
                    title.minimumScaleFactor(0.7)
                }
                if showMacros {
                    macroInlineRow
                        .transition(.opacity)
                }
            }
        }
        .animation(AppMotion.ease(duration: AppMotion.Duration.sectionContentTranslate), value: showMacros)
        .contentShape(Rectangle())
        .onTapGesture(perform: toggleOpen)
    }

    private func headerRow(showsMacros: Bool, @ViewBuilder title: () -> some View) -> some View {
        HStack(alignment: .center, spacing: 0) {
            title()
            Spacer(minLength: 8)
            if showsMacros {
                macroInlineRow
                    .transition(.opacity)
                macroDivider
                    .transition(.opacity)
            }
            kcalTotal
                .layoutPriority(1)
        }
    }

    private var title: some View {
        HStack(alignment: .center, spacing: 6) {
            Text(meal.displayName)
                .font(AppFont.title2)
                .kerning(0.35)
                .foregroundStyle(AppColor.textPrimary)
                .lineLimit(1)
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
    }

    private func toggleOpen() {
        guard hasItems else { return }
        withAnimation(AppMotion.ease(duration: AppMotion.Duration.rowCollapse)) {
            open.toggle()
        }
    }

    private var macroInlineRow: some View {
        HStack(alignment: .center, spacing: 8) {
            MealMacroInline(grams: totalMacros.p, color: AppColor.accentProtein)
            MealMacroInline(grams: totalMacros.f, color: AppColor.accentFat)
            MealMacroInline(grams: totalMacros.c, color: AppColor.accentCarbs)
        }
        .fixedSize()
    }

    private var macroDivider: some View {
        Capsule()
            .fill(AppColor.separator)
            .frame(width: 1, height: 13)
            .padding(.leading, 10)
            .padding(.trailing, 8)
    }

    private var kcalTotal: some View {
        KcalValueLabel(
            value: KcalFormat.plain(totalKcal),
            valueKerning: 0,
            unitFont: Font.system(size: 12, weight: .medium),
            valueTransition: AnyView(
                AnimatedNumber(
                    value: Double(totalKcal),
                    font: AppFont.mealKcal,
                    color: AppColor.textPrimary
                ) { KcalFormat.plain($0) }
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
                font: Font.system(size: 15),
                color: AppColor.textSecondary
            )
            .padding(.vertical, Self.addRowPadding)
            .contentShape(Rectangle())
            .onTapGesture(perform: toggleOpen)
            Spacer(minLength: 0)
            Button {
                onAdd()
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: "plus.circle")
                        .font(.system(size: 17, weight: .medium))
                        .foregroundStyle(AppColor.textLink)
                    Text("Add")
                        .font(.system(size: 15, weight: .medium))
                        .foregroundStyle(AppColor.textLink)
                }
                .padding(.vertical, Self.addRowPadding)
                .padding(.leading, 16)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 16)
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
        if !hasItems { return String(localized: "No food logged.") }
        return String(localized: "\(visibleEntries.count) items")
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
}

private struct MealMacroInline: View {

    let grams: Double
    let color: Color

    var body: some View {
        HStack(alignment: .center, spacing: 4) {
            Circle()
                .fill(color)
                .frame(width: 6, height: 6)
            Text("\(grams.wholeNumber)")
                .font(.system(size: 13, weight: .semibold, design: .rounded).monospacedDigit())
                .kerning(-0.1)
                .foregroundStyle(AppColor.textSecondary)
        }
    }
}
