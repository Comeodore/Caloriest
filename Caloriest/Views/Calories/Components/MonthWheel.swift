import SwiftUI

struct MonthWheel: View {

    @Binding var month: CalendarDay
    let years: ClosedRange<Int>

    var body: some View {
        HStack(spacing: 0) {
            Picker("Month", selection: monthOfYear) {
                ForEach(1...12, id: \.self) { number in
                    Text(AppCalendar.formatted(CalendarDay(year: month.year, month: number, day: 1), format: "LLLL"))
                }
            }
            Picker("Year", selection: year) {
                ForEach(years, id: \.self) { year in
                    Text(String(year))
                }
            }
        }
        .pickerStyle(.wheel)
        .labelsHidden()
    }

    private var monthOfYear: Binding<Int> {
        Binding(
            get: { month.month },
            set: { month = CalendarDay(year: month.year, month: $0, day: 1) }
        )
    }

    private var year: Binding<Int> {
        Binding(
            get: { month.year },
            set: { month = CalendarDay(year: $0, month: month.month, day: 1) }
        )
    }
}
