import SwiftUI

struct WeekNav: View {

    private static let prevNextSize: CGFloat = 32
    private static let chevronGlyphSize: CGFloat = 15
    private static let dayChipDateSize: CGFloat = 22
    private static let loggedDotSize: CGFloat = 5
    private static let selectionSize: CGFloat = 38

    let weekDays: [CalendarDay]
    let selected: CalendarDay
    let today: CalendarDay
    let loggedDays: Set<CalendarDay>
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
    }

    private var nextButton: some View {
        Button {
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
            ForEach(weekDays, id: \.iso) { day in
                Text(AppCalendar.formatted(day, format: "ccc"))
                    .font(AppFont.eyebrow)
                    .kerning(0.4)
                    .foregroundStyle(AppColor.textSecondary)
                    .frame(maxWidth: .infinity)
            }
        }
    }

    private var dayRow: some View {
        HStack(spacing: 0) {
            ForEach(weekDays, id: \.iso) { day in
                dayChip(for: day)
            }
        }
    }

    private func dayChip(for day: CalendarDay) -> some View {
        let isSelected = day == selected
        let isToday = day == today
        return Button {
            onSelect(day)
        } label: {
            VStack(spacing: 4) {
                Text("\(day.day)")
                    .font(
                        .system(
                            size: Self.dayChipDateSize,
                            weight: isSelected || isToday ? .bold : .medium,
                            design: .rounded
                        )
                        .monospacedDigit()
                    )
                    .kerning(-0.4)
                    .foregroundStyle(numberColor(for: day))
                    .frame(maxWidth: Self.selectionSize)
                    .frame(height: Self.selectionSize)
                    .background(Circle().fill(isSelected ? AppColor.accentCta : Color.clear))
                    .animation(AppMotion.ease(duration: AppMotion.Duration.segmentedThumb), value: isSelected)
                Circle()
                    .fill(loggedDays.contains(day) ? AppColor.accentSystem : Color.clear)
                    .frame(width: Self.loggedDotSize, height: Self.loggedDotSize)
                    .animation(
                        AppMotion.ease(duration: AppMotion.Duration.segmentedThumb),
                        value: loggedDays.contains(day)
                    )
            }
            .padding(.bottom, 4)
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func numberColor(for day: CalendarDay) -> Color {
        if day == selected { return AppColor.textOnAccent }
        if day == today { return AppColor.accentSystem }
        return day > today ? AppColor.textTertiary : AppColor.textPrimary
    }

    private var stripTransition: AnyTransition {
        let offsetIn: CGFloat = direction >= 0 ? 14 : -14
        return .asymmetric(
            insertion: .opacity.combined(with: .offset(x: offsetIn, y: 0)),
            removal: .identity
        )
    }
}
