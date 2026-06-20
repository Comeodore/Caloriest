import CaloriestShared
import OSLog
import SwiftUI

struct WeekNav: View {

    private static let logger: Logger = .caloriest(.diary)
    private static let dowLabels = ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"]
    private static let prevNextSize: CGFloat = 32
    private static let chevronGlyphSize: CGFloat = 15
    private static let dayChipDateSize: CGFloat = 22
    private static let todayDotSize: CGFloat = 4

    let weekDays: [CalendarDay]
    let selected: CalendarDay
    let today: CalendarDay
    let onSelect: (CalendarDay) -> Void
    let onPrev: () -> Void
    let onNext: () -> Void

    @State private var direction: Int = 0
    @State private var animationKey: Int = 0
    @State private var prevWeekStartKey: String = ""

    private var weekStartKey: String {
        weekDays.first?.iso ?? ""
    }

    var body: some View {
        CaloriesCardSurface(padding: 12) {
            HStack(alignment: .center, spacing: 4) {
                prevButton
                stripBody
                nextButton
            }
        }
        .onAppear {
            if prevWeekStartKey.isEmpty {
                prevWeekStartKey = weekStartKey
            }
        }
        .onChange(of: weekStartKey) { _, newKey in
            updateDirection(newKey: newKey)
            animationKey &+= 1
        }
    }

    private func updateDirection(newKey: String) {
        defer { prevWeekStartKey = newKey }
        guard !prevWeekStartKey.isEmpty, prevWeekStartKey != newKey else { return }
        guard let oldDate = CalendarDay(iso: prevWeekStartKey),
              let newDate = CalendarDay(iso: newKey) else { return }
        direction = newDate > oldDate ? 1 : -1
    }

    private var prevButton: some View {
        Button {
            Self.logger.info("[Diary] WeekNav.prev tap weekStart=\(weekStartKey, privacy: .public)")
            onPrev()
        } label: {
            Image(systemName: "chevron.left")
                .font(.system(size: Self.chevronGlyphSize, weight: .medium))
                .foregroundStyle(AppColor.textPrimary)
                .frame(width: Self.prevNextSize, height: Self.prevNextSize)
                .background(
                    Circle().fill(AppColor.bgTint)
                )
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Previous week")
    }

    private var nextButton: some View {
        Button {
            Self.logger.info("[Diary] WeekNav.next tap weekStart=\(weekStartKey, privacy: .public)")
            onNext()
        } label: {
            Image(systemName: "chevron.right")
                .font(.system(size: Self.chevronGlyphSize, weight: .medium))
                .foregroundStyle(AppColor.textPrimary)
                .frame(width: Self.prevNextSize, height: Self.prevNextSize)
                .background(
                    Circle().fill(AppColor.bgTint)
                )
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Next week")
    }

    private var stripBody: some View {
        VStack(alignment: .center, spacing: 0) {
            dowHeader
                .padding(.bottom, 6)
            ZStack {
                dayRow
                    .id(animationKey)
                    .transition(stripTransition)
            }
            .transaction(value: animationKey) { txn in
                if !txn.disablesAnimations {
                    txn.animation = AppMotion.standard(duration: AppMotion.Duration.weekStripSlide)
                }
            }
        }
        .frame(maxWidth: .infinity)
        .clipped()
    }

    private var dowHeader: some View {
        HStack(spacing: 0) {
            ForEach(Self.dowLabels, id: \.self) { label in
                Text(label)
                    .font(AppFont.eyebrow)
                    .kerning(0.4)
                    .foregroundStyle(AppColor.textSecondary)
                    .frame(maxWidth: .infinity)
            }
        }
    }

    private var dayRow: some View {
        HStack(spacing: 0) {
            ForEach(Array(weekDays.enumerated()), id: \.element.iso) { offset, day in
                dayChip(for: day, column: offset + 1)
            }
        }
    }

    private func dayChip(for day: CalendarDay, column: Int) -> some View {
        let isSelected = day == selected
        let isToday = day == today
        let accessibilityID = isToday
            ? AccessibilityID.Calories.WeekNav.currentDayCell
            : AccessibilityID.Calories.WeekNav.dayCell(column: column)
        return Button {
            Self.logger
                .info("[Diary] WeekNav.dayChip tap day=\(day.iso, privacy: .public) isToday=\(isToday, privacy: .public)")
            onSelect(day)
        } label: {
            VStack(spacing: 3) {
                Text("\(day.day)")
                    .font(
                        .system(
                            size: Self.dayChipDateSize,
                            weight: isSelected ? .bold : .medium,
                            design: .rounded
                        )
                        .monospacedDigit()
                    )
                    .kerning(-0.4)
                    .foregroundStyle(isSelected ? AppColor.accentSystem : AppColor.textPrimary)
                    .animation(AppMotion.ease(duration: 0.2), value: isSelected)
                Circle()
                    .fill(isToday ? AppColor.accentSystem : Color.clear)
                    .frame(width: Self.todayDotSize, height: Self.todayDotSize)
            }
            .padding(.top, 4)
            .padding(.bottom, 6)
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(accessibilityID)
    }

    private var stripTransition: AnyTransition {
        let offsetIn: CGFloat = direction >= 0 ? 14 : -14
        return .asymmetric(
            insertion: .opacity.combined(with: .offset(x: offsetIn, y: 0)),
            removal: .identity
        )
    }
}
