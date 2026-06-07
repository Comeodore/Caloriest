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
    @State private var renderOpen: Bool

    init(
        isOpen: Bool,
        weekDays: [CalendarDay],
        selected: CalendarDay,
        today: CalendarDay,
        onSelect: @escaping (CalendarDay) -> Void,
        onPrev: @escaping () -> Void,
        onNext: @escaping () -> Void
    ) {
        self.isOpen = isOpen
        self.weekDays = weekDays
        self.selected = selected
        self.today = today
        self.onSelect = onSelect
        self.onPrev = onPrev
        self.onNext = onNext
        _renderOpen = State(initialValue: isOpen)
    }

    var body: some View {
        ZStack(alignment: .top) {
            inner
                .fixedSize(horizontal: false, vertical: true)
                .measuredHeight($measuredHeight)
                .hidden()
                .accessibilityHidden(true)
            inner
                .fixedSize(horizontal: false, vertical: true)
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
        .frame(height: collapsedHeight, alignment: .top)
        .frame(maxWidth: .infinity)
        .clipped()
        .onAppear {
            Self.logger.info("[Diary] CalendarStrip.appear isOpen=\(isOpen, privacy: .public)")
        }
        .onChange(of: isOpen) { _, newValue in
            Self.logger.info("[Diary] CalendarStrip.toggle isOpen=\(newValue, privacy: .public)")
            withAnimation(AppMotion.ease(duration: AppMotion.Duration.disclosureGrid)) {
                renderOpen = newValue
            }
        }
    }

    private var collapsedHeight: CGFloat? {
        guard measuredHeight > 0 else { return renderOpen ? nil : 0 }
        return renderOpen ? measuredHeight : 0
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
