import SwiftUI

struct WeekdayHeader: View {

    let week: [CalendarDay]

    var body: some View {
        HStack(spacing: 0) {
            ForEach(week, id: \.iso) { day in
                Text(AppCalendar.formatted(day, format: "ccc"))
                    .font(AppFont.eyebrow)
                    .kerning(0.4)
                    .foregroundStyle(AppColor.textSecondary)
                    .frame(maxWidth: .infinity)
            }
        }
        .padding(.bottom, 6)
    }
}
