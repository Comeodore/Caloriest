import SwiftUI

struct DayPickerSheet: View {

    static let height: CGFloat = 400

    let uid: String
    let selected: CalendarDay
    let onSelect: (CalendarDay) -> Void

    @Environment(DayClock.self) private var dayClock
    @Environment(\.dismiss) private var dismiss
    @State private var month: CalendarDay?
    @State private var loggedDays: Set<CalendarDay> = []

    init(uid: String, selected: CalendarDay, onSelect: @escaping (CalendarDay) -> Void) {
        self.uid = uid
        self.selected = selected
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
                loggedDays: loggedDays,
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
        guard let days = month?.wholeMonth else { return }
        for await logged in DiaryRepository().observeLoggedDays(uid: uid, from: days.lowerBound, through: days.upperBound) {
            loggedDays = loggedDays.filter { !days.contains($0) }.union(logged)
        }
    }
}
