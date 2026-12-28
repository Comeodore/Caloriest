import SwiftUI
import UIKit

struct TrendChartCard: View {

    struct Plot {

        private static let symbolLimit: Int = 32

        let samples: [DaySample]
        let visible: [DaySample]
        let axis: TrendChartAxis
        let scale: TrendChartScale
        let xDomain: ClosedRange<Date>
        let targetLine: Double?
        let showsSymbols: Bool

        static func make(
            samples: [DaySample],
            visible: [DaySample],
            range: TrendRange,
            target: Double?,
            now: Date
        ) -> Plot {
            let scale = TrendChartScale.make(visible: visible.map(\.value), target: target)
                ?? TrendChartScale.make(visible: samples.map(\.value), target: nil)
                ?? .fallback
            let xDomain = range.domain(visible: visible, now: now)
            return Plot(
                samples: samples,
                visible: visible,
                axis: TrendChartAxis(domain: xDomain),
                scale: scale,
                xDomain: xDomain,
                targetLine: scale.showsTargetLine ? target : nil,
                showsSymbols: !visible.isEmpty && visible.count <= symbolLimit
            )
        }
    }

    static let regularHeight: CGFloat = 248
    static let compactHeight: CGFloat = 168
    static let calloutBandHeight: CGFloat = 46

    let plot: Plot
    let unit: MeasureUnit
    var plotHeight: CGFloat = Self.regularHeight
    var onlyEntryHint: LocalizedStringKey?

    @State private var rawSelection: Date?

    var body: some View {
        GlassSurface(radius: Radius.card, padding: 14, alignment: .center) {
            VStack(spacing: 0) {
                Color.clear
                    .frame(height: Self.calloutBandHeight)
                    .overlay {
                        if let hint, selected == nil {
                            hintLabel(hint)
                        }
                    }
                TrendChart(geometry: plot.geometry, unit: unit, selected: selected, rawSelection: $rawSelection)
                    .frame(height: plotHeight)
                    .overlay {
                        if plot.visible.isEmpty {
                            hintLabel("No entries in this period")
                        }
                    }
            }
        }
        .geometryGroup()
    }

    private var selected: DaySample? {
        guard let rawSelection else { return nil }
        return plot.samples
            .lazy
            .filter { plot.xDomain.contains($0.date) }
            .min { abs($0.date.timeIntervalSince(rawSelection)) < abs($1.date.timeIntervalSince(rawSelection)) }
    }

    private var hint: LocalizedStringKey? {
        guard plot.visible.count == 1 else { return nil }
        return plot.samples.count == 1 ? onlyEntryHint : "Only one entry in this period"
    }

    private func hintLabel(_ text: LocalizedStringKey) -> some View {
        Text(text)
            .font(AppFont.footnote)
            .foregroundStyle(AppColor.textSecondary)
            .multilineTextAlignment(.center)
            .padding(.horizontal, 12)
            .allowsHitTesting(false)
    }
}

private extension TrendChartCard.Plot {

    private static let axisFont = UIFont.systemFont(ofSize: 11, weight: .medium)

    var geometry: TrendChartGeometry {
        let ticks = scale.ticks.map { value in
            TrendChartGeometry.Tick(
                value: value,
                text: DecimalText.shown(MacroFormat.decimal(value, precision: scale.tickPrecision)),
                opacity: 1
            )
        }
        return TrendChartGeometry(
            points: samples.map { .init(id: $0.id, date: $0.date, value: $0.value) },
            yDomain: scale.domain,
            xDomain: xDomain,
            peak: samples.map(\.value).max() ?? scale.upper,
            ticks: ticks,
            tickWidth: ticks.map { Self.axisFont.width(of: $0.text) }.max() ?? 0,
            dateLabels: axis.labels.map { .init(date: $0, text: dateLabel($0), opacity: 1) },
            target: targetLine,
            targetOpacity: targetLine == nil ? 0 : 1,
            symbolOpacity: showsSymbols ? 1 : 0,
            latestOpacity: visible.isEmpty ? 0 : 1
        )
    }

    private func dateLabel(_ date: Date) -> String {
        switch axis.unit {
        case .day: date.formatted(.dateTime.day().month(.abbreviated))
        case .month where axis.showsYear: date.formatted(.dateTime.month(.abbreviated).year())
        case .month: date.formatted(.dateTime.month(.abbreviated))
        }
    }
}
