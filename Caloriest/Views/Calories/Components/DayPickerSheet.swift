import SwiftUI

struct DayPickerSheet: View {

    let selected: CalendarDay
    let onSelect: (CalendarDay) -> Void

    @Environment(\.dismiss) private var dismiss

    private var choice: Binding<Date> {
        Binding(
            get: { selected.date() ?? AppClock.now() },
            set: { date in
                onSelect(CalendarDay(date: date, timeZone: .current))
                dismiss()
            }
        )
    }

    var body: some View {
        VStack(spacing: 0) {
            SheetHeader(title: String(localized: "Choose a date"), leading: .cancel { dismiss() })
            DatePicker("Choose a date", selection: choice, displayedComponents: .date)
                .datePickerStyle(.graphical)
                .labelsHidden()
                .environment(\.calendar, AppCalendar.shared)
                .tint(AppColor.accentSystem)
                .padding(.horizontal, 16)
            Spacer(minLength: 0)
        }
        .background(SheetBackground().ignoresSafeArea())
        .presentationDetents([.height(460)])
    }
}
