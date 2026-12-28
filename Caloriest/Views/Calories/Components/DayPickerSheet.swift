import SwiftUI

struct DayPickerSheet: View {

    static let height: CGFloat = 400

    let selected: CalendarDay
    let lastDay: CalendarDay?
    let markedDays: Set<CalendarDay>?
    let onSelect: (CalendarDay) -> Void

    @Environment(DayClock.self) private var dayClock
    @Environment(\.dismiss) private var dismiss
    @State private var month: CalendarDay?
    @State private var loggedDays: Set<CalendarDay> = []

    init(
        selected: CalendarDay,
        lastDay: CalendarDay? = nil,
        markedDays: Set<CalendarDay>? = nil,
        onSelect: @escaping (CalendarDay) -> Void
    ) {
        self.selected = selected
        self.lastDay = lastDay
        self.markedDays = markedDays
        self.onSelect = onSelect
        _month = State(initialValue: selected.firstOfMonth())
    }

    var body: some View {
        VStack(spacing: 0) {
            SheetHeader(title: String(localized: "Choose a date"), leading: .cancel { dismiss() })
                .padding(.bottom, 8)
            MonthCalendar(
                month: $month,
                selected: selected,
                today: dayClock.today,
                lastDay: lastDay,
                markedDays: markedDays ?? loggedDays,
                onSelect: choose
            )
            .padding(.bottom, 6)
            Spacer(minLength: 0)
        }
        .background(SheetBackground().ignoresSafeArea())
        .presentationDetents([.height(Self.height)])
        .task(id: month) {
            await followLoggedDays()
        }
    }

    private func choose(_ day: CalendarDay) {
        onSelect(day)
        dismiss()
    }

    private func followLoggedDays() async {
        guard markedDays == nil, let days = month?.wholeMonth else { return }
        for await logged in DiaryRepository().observeLoggedDays(from: days.lowerBound, through: days.upperBound) {
            loggedDays = loggedDays.filter { !days.contains($0) }.union(logged)
        }
    }
}
