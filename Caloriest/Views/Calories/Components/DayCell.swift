import SwiftUI

struct DayCell: View {

    static let height: CGFloat = selectionSize + dotGap + dotSize

    private static let numberSize: CGFloat = 22
    private static let selectionSize: CGFloat = 34
    private static let dotGap: CGFloat = 2
    private static let dotSize: CGFloat = 5

    let day: CalendarDay
    let selected: CalendarDay
    let today: CalendarDay
    let isMarked: Bool
    let onSelect: (CalendarDay) -> Void

    private var isSelected: Bool {
        day == selected
    }

    private var numberColor: Color {
        if isSelected { return AppColor.textOnAccent }
        if day == today { return AppColor.accentSystem }
        return day > today ? AppColor.textTertiary : AppColor.textPrimary
    }

    var body: some View {
        Button {
            onSelect(day)
        } label: {
            VStack(spacing: Self.dotGap) {
                Text("\(day.day)")
                    .font(
                        .system(
                            size: Self.numberSize,
                            weight: isSelected || day == today ? .bold : .medium,
                            design: .rounded
                        )
                        .monospacedDigit()
                    )
                    .kerning(-0.4)
                    .foregroundStyle(numberColor)
                    .frame(maxWidth: Self.selectionSize)
                    .frame(height: Self.selectionSize)
                    .background(Circle().fill(isSelected ? AppColor.accentCta : Color.clear))
                    .animation(AppMotion.ease(duration: AppMotion.Duration.segmentedThumb), value: isSelected)
                Circle()
                    .fill(isMarked ? AppColor.accentSystem : Color.clear)
                    .frame(width: Self.dotSize, height: Self.dotSize)
                    .animation(AppMotion.ease(duration: AppMotion.Duration.segmentedThumb), value: isMarked)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
