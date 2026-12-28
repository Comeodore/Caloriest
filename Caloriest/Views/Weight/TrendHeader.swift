import SwiftUI

struct TrendHeader: View {

    let latest: DaySample
    let first: DaySample?
    let change: Double?
    let range: TrendRange
    let unit: MeasureUnit
    let today: CalendarDay
    var note: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text("Current")
                .eyebrowStyle()
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                AnimatedNumber(
                    value: latest.value,
                    animation: AppMotion.countTweenShort.delay(AppMotion.Duration.sheetClears),
                    font: AppFont.heroRemaining,
                    color: AppColor.textPrimary,
                    kerning: -0.6,
                    opticalFont: AppUIFont.heroNumber
                ) { Quantity.tenths($0) }
                Text(unit.short)
                    .font(AppFont.unitLabel)
                    .foregroundStyle(AppColor.textSecondary)
                Spacer(minLength: 12)
                if let changeText {
                    Text(changeText)
                        .font(AppFont.footnote)
                        .foregroundStyle(AppColor.textSecondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                        .monospacedDigit()
                        .contentTransition(.numericText(value: change ?? 0))
                }
            }
            Text(latest.day.title(relativeTo: today, format: latest.day.shortDateFormat(relativeTo: today)))
                .font(AppFont.footnote)
                .foregroundStyle(AppColor.textSecondary)
            if let note {
                Text(note)
                    .font(AppFont.footnote)
                    .foregroundStyle(AppColor.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var changeText: String? {
        guard let change, let first else { return nil }
        let since = range.isCovered(from: first.date, now: today.date() ?? AppClock.now())
            ? nil
            : AppCalendar.formatted(first.day, format: first.day.shortDateFormat(relativeTo: today))
        guard Quantity.number(abs(change)) != Quantity.number(0) else {
            return since.map { String(localized: "No change since \($0)") } ?? range.noChangeText
        }
        let text = (change > 0 ? "+" : "−") + unit.text(abs(change))
        return since.map { String(localized: "\(text) since \($0)") } ?? range.changeText(text)
    }
}
