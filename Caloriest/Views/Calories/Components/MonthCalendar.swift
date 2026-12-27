import SwiftUI

struct MonthCalendar: View {

    private static let yearsBack = 10
    private static let yearsAhead = 1
    private static let mostWeeksInAMonth = 6
    private static let leastGapBetweenWeeks: CGFloat = 4
    private static let pageHeight = DayCell.height * CGFloat(mostWeeksInAMonth)
        + leastGapBetweenWeeks * CGFloat(mostWeeksInAMonth - 1)

    @Binding var month: CalendarDay?
    let selected: CalendarDay
    let today: CalendarDay
    let loggedDays: Set<CalendarDay>
    let onSelect: (CalendarDay) -> Void

    @State private var isChoosingMonth = false

    private var years: ClosedRange<Int> {
        (today.year - Self.yearsBack)...(today.year + Self.yearsAhead)
    }

    private var months: [CalendarDay] {
        years.flatMap { year in
            (1...12).map { CalendarDay(year: year, month: $0, day: 1) }
        }
    }

    private var shownMonth: CalendarDay {
        month ?? selected.firstOfMonth()
    }

    var body: some View {
        VStack(spacing: 0) {
            monthBar
                .padding(.horizontal, 24)
                .padding(.bottom, 10)
            ZStack {
                daysOfMonth
                    .opacity(isChoosingMonth ? 0 : 1)
                    .allowsHitTesting(!isChoosingMonth)
                if isChoosingMonth {
                    MonthWheel(month: Binding(get: { shownMonth }, set: { month = $0 }), years: years)
                        .padding(.horizontal, 24)
                        .transition(.opacity)
                }
            }
        }
    }

    private var monthBar: some View {
        HStack(spacing: 16) {
            monthButton
            Spacer(minLength: 0)
            HStack(spacing: 16) {
                StepButton(systemImage: "chevron.left", kind: .page) { turnPage(by: -1) }
                StepButton(systemImage: "chevron.right", kind: .page) { turnPage(by: 1) }
            }
            .opacity(isChoosingMonth ? 0 : 1)
            .allowsHitTesting(!isChoosingMonth)
        }
    }

    private var monthButton: some View {
        Button {
            withAnimation(AppMotion.ease) { isChoosingMonth.toggle() }
        } label: {
            HStack(spacing: 6) {
                Text(AppCalendar.formatted(shownMonth, format: "MMMM yyyy"))
                    .font(AppFont.headline)
                    .foregroundStyle(isChoosingMonth ? AppColor.textLink : AppColor.textPrimary)
                Image(systemName: "chevron.down")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(AppColor.textLink)
                    .rotationEffect(.degrees(isChoosingMonth ? 0 : -90))
            }
            .frame(height: 32)
            .contentShape(Rectangle().inset(by: -6))
        }
        .buttonStyle(.plain)
    }

    private var daysOfMonth: some View {
        VStack(spacing: 0) {
            WeekdayHeader(week: today.week)
                .padding(.horizontal, 16)
            monthPages
        }
    }

    private var monthPages: some View {
        ScrollView(.horizontal) {
            LazyHStack(alignment: .top, spacing: 0) {
                ForEach(months, id: \.self) { month in
                    page(of: month)
                        .frame(height: Self.pageHeight)
                        .padding(.horizontal, 16)
                        .containerRelativeFrame(.horizontal)
                }
            }
            .scrollTargetLayout()
        }
        .scrollTargetBehavior(.paging)
        .scrollPosition(id: $month)
        .scrollIndicators(.hidden)
        .frame(height: Self.pageHeight)
    }

    private func page(of month: CalendarDay) -> some View {
        let days = month.wholeMonth
        let weeks = month.weeksOfMonth
        return VStack(spacing: 0) {
            ForEach(weeks, id: \.first) { week in
                HStack(spacing: 0) {
                    ForEach(week, id: \.self) { day in
                        DayCell(
                            day: day,
                            selected: selected,
                            today: today,
                            hasFood: loggedDays.contains(day),
                            onSelect: onSelect
                        )
                        .opacity(days.contains(day) ? 1 : 0)
                        .allowsHitTesting(days.contains(day))
                    }
                }
                .frame(maxHeight: week == weeks.last ? DayCell.height : .infinity)
            }
        }
    }

    private func turnPage(by offset: Int) {
        let target = shownMonth.firstOfMonth(shiftedBy: offset)
        guard months.contains(target) else { return }
        withAnimation(AppMotion.standard) { month = target }
    }
}
