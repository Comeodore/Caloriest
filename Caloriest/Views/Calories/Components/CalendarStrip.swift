import OSLog
import SwiftUI

struct CalendarStrip: View {

    private static let logger: Logger = .caloriest(.diary)

    let isOpen: Bool
    let weekDays: [CalendarDay]
    let selected: CalendarDay
    let today: CalendarDay
    let onSelect: (CalendarDay) -> Void
    let onPrev: () -> Void
    let onNext: () -> Void

    @State private var measuredHeight: CGFloat = 0

    var body: some View {
        ZStack(alignment: .top) {
            inner
                .fixedSize(horizontal: false, vertical: true)
                .measuredHeight($measuredHeight)
                .hidden()
                .accessibilityHidden(true)
            inner
                .compositingGroup()
                .opacity(isOpen ? 1 : 0)
                .animation(
                    AppMotion.ease(duration: AppMotion.Duration.weekNavContentOpacity)
                        .delay(AppMotion.Duration.weekNavContentOpacityDelay),
                    value: isOpen
                )
                .offset(y: isOpen ? 0 : -6)
                .animation(
                    AppMotion.ease(duration: AppMotion.Duration.weekNavContentTranslate)
                        .delay(AppMotion.Duration.weekNavContentTranslateDelay),
                    value: isOpen
                )
                .accessibilityHidden(!isOpen)
        }
        .frame(height: isOpen ? measuredHeight : 0, alignment: .top)
        .frame(maxWidth: .infinity)
        .clipped()
        .onAppear {
            Self.logger.info("[Diary] CalendarStrip.appear isOpen=\(isOpen, privacy: .public)")
        }
        .onChange(of: isOpen) { _, newValue in
            Self.logger.info("[Diary] CalendarStrip.toggle isOpen=\(newValue, privacy: .public)")
        }
    }

    private var inner: some View {
        WeekNav(
            weekDays: weekDays,
            selected: selected,
            today: today,
            onSelect: onSelect,
            onPrev: onPrev,
            onNext: onNext
        )
        .padding(.horizontal, 16)
        .padding(.top, 4)
        .padding(.bottom, 8)
    }
}
