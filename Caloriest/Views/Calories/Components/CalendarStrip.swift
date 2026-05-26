import OSLog
import SwiftUI

struct CalendarStrip: View {

    private static let logger = Logger(subsystem: "com.caloriest.app", category: "Diary")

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
                .background(heightProbe)
                .hidden()
                .accessibilityHidden(true)
            inner
                .compositingGroup()
                .opacity(isOpen ? 1 : 0)
                .offset(y: isOpen ? 0 : -6)
                .accessibilityHidden(!isOpen)
        }
        .frame(height: isOpen ? measuredHeight : 0, alignment: .top)
        .frame(maxWidth: .infinity)
        .clipped()
        .animation(
            AppMotion.ease(duration: AppMotion.Duration.disclosureGrid),
            value: isOpen
        )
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

    private var heightProbe: some View {
        GeometryReader { proxy in
            Color.clear
                .preference(key: CalendarStripHeightKey.self, value: proxy.size.height)
        }
        .onPreferenceChange(CalendarStripHeightKey.self) { value in
            Task { @MainActor in
                if value > 0, abs(measuredHeight - value) > 0.5 {
                    measuredHeight = value
                }
            }
        }
    }
}

private struct CalendarStripHeightKey: PreferenceKey {

    static let defaultValue: CGFloat = 0

    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = max(value, nextValue())
    }
}
