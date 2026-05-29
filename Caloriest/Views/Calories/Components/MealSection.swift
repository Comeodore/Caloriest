import CaloriestShared
import OSLog
import SwiftUI

struct MealSection: View {

    private static let logger = Logger(subsystem: "com.caloriest.app", category: "Diary")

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
    }

    private var header: some View {
        HStack(alignment: .center, spacing: 0) {
            HStack(alignment: .center, spacing: 6) {
                Text(meal.displayName)
                    .font(.system(size: 22, weight: .bold, design: .default))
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
        HStack(alignment: .firstTextBaseline, spacing: 2) {
            Text("\(totalKcal)")
                .font(.system(size: 17, weight: .bold, design: .rounded).monospacedDigit())
                .foregroundStyle(AppColor.textPrimary)
                .contentTransition(.numericText(value: Double(totalKcal)))
                .animation(AppMotion.ease(duration: AppMotion.Duration.ringDashoffset), value: totalKcal)
            Text("kcal")
                .font(.system(size: 12, weight: .medium, design: .default))
                .foregroundStyle(AppColor.textSecondary)
        }
    }

    private var cardBody: some View {
        VStack(spacing: 0) {
            topAddRow
            entriesBody
        }
    }

    private var topAddRow: some View {
        HStack(alignment: .center, spacing: 0) {
            Text(itemCountOrEmpty)
                .font(.system(size: 15, weight: .regular, design: .default).monospacedDigit())
                .foregroundStyle(AppColor.textSecondary)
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
            if hasItems && open {
                Rectangle()
                    .fill(AppColor.separator)
                    .frame(height: 0.5)
            }
        }
    }

    private var itemCountOrEmpty: String {
        if !hasItems { return "No food logged." }
        return visibleEntries.count == 1 ? "1 item" : "\(visibleEntries.count) items"
    }

    private var entriesBody: some View {
        let expanded = hasItems && open
        let height: CGFloat? = expanded ? (entriesMeasuredHeight > 0 ? entriesMeasuredHeight : nil) : 0
        return entryRows
            .background(entriesHeightProbe)
            .opacity(expanded ? 1 : 0)
            .offset(y: expanded ? 0 : -4)
            .frame(height: height, alignment: .top)
            .frame(maxWidth: .infinity)
            .clipped()
            .animation(
                AppMotion.ease(duration: AppMotion.Duration.ringDashoffset),
                value: entriesMeasuredHeight
            )
    }

    private var entryRows: some View {
        VStack(spacing: 0) {
            ForEach(Array(visibleEntries.enumerated()), id: \.element.id) { index, entry in
                MealRow(entry: entry, uid: uid)
                    .overlay(alignment: .bottom) {
                        if index < visibleEntries.count - 1 {
                            Rectangle()
                                .fill(AppColor.separator)
                                .frame(height: 0.5)
                        }
                    }
                    .accessibilityElement(children: .contain)
                    .accessibilityIdentifier(AccessibilityID.Calories.mealRowID(in: meal, at: index))
                    .transition(
                        .asymmetric(
                            insertion: .move(edge: .top).combined(with: .opacity),
                            removal: .move(edge: .bottom).combined(with: .opacity)
                        )
                    )
            }
        }
        .animation(
            AppMotion.ease(duration: AppMotion.Duration.ringDashoffset),
            value: visibleEntries.map { $0.id ?? "" }
        )
    }

    private var entriesHeightProbe: some View {
        GeometryReader { proxy in
            Color.clear
                .preference(key: MealSectionEntriesHeightKey.self, value: proxy.size.height)
        }
        .onPreferenceChange(MealSectionEntriesHeightKey.self) { value in
            Task { @MainActor in
                if value > 0, abs(entriesMeasuredHeight - value) > 0.5 {
                    entriesMeasuredHeight = value
                }
            }
        }
    }
}

private struct MealSectionEntriesHeightKey: PreferenceKey {

    static let defaultValue: CGFloat = 0

    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = max(value, nextValue())
    }
}
