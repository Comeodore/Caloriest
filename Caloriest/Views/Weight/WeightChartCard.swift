import Charts
import SwiftUI

struct WeightChartCard: View {

    struct Plot {

        private static let symbolLimit: Int = 32
        private static let symbolCandidateLimit: Int = 40

        let samples: [WeightSample]
        let visible: [WeightSample]
        let symbolSamples: [WeightSample]
        let axis: WeightChartAxis
        let scale: WeightChartScale
        let xDomain: ClosedRange<Date>
        let targetLineKg: Double?
        let showsSymbols: Bool

        static func make(
            samples: [WeightSample],
            visible: [WeightSample],
            range: WeightRange,
            targetKg: Double?,
            now: Date
        ) -> Plot {
            let scale = WeightChartScale.make(visibleKg: visible.map(\.kg), targetKg: targetKg)
                ?? WeightChartScale.make(visibleKg: samples.map(\.kg), targetKg: nil)
                ?? .fallback
            let xDomain = range.domain(visible: visible, now: now)
            return Plot(
                samples: samples,
                visible: visible,
                symbolSamples: Array(samples.suffix(symbolCandidateLimit)),
                axis: WeightChartAxis(domain: xDomain),
                scale: scale,
                xDomain: xDomain,
                targetLineKg: scale.showsTargetLine ? targetKg : nil,
                showsSymbols: !visible.isEmpty && visible.count <= symbolLimit
            )
        }
    }

    static let regularHeight: CGFloat = 248
    static let compactHeight: CGFloat = 168
    private static let symbolSize: CGFloat = 24
    private static let selectionSymbolSize: CGFloat = 64
    private static let calloutWidth: CGFloat = 96
    private static let calloutHeight: CGFloat = 42
    private static let calloutTopInset: CGFloat = 2
    private static let calloutBandHeight: CGFloat = 46
    private static let emptyGlyphSide: CGFloat = 60
    private static let emptyGlyphRadius: CGFloat = 16

    let plot: Plot
    var plotHeight: CGFloat = Self.regularHeight

    @State private var rawSelection: Date?

    var body: some View {
        GlassSurface(radius: Radius.card, padding: 14, alignment: .center) {
            if plot.samples.isEmpty {
                emptyPlate
            } else {
                VStack(spacing: 0) {
                    Color.clear
                        .frame(height: Self.calloutBandHeight)
                        .overlay {
                            if let hint, selected == nil {
                                hintLabel(hint)
                            }
                        }
                    chart
                        .frame(height: plotHeight)
                        .overlay {
                            if plot.visible.isEmpty {
                                hintLabel("No entries in this period")
                            }
                        }
                }
            }
        }
    }

    private var selected: WeightSample? {
        guard let rawSelection else { return nil }
        return plot.samples
            .lazy
            .filter { plot.xDomain.contains($0.date) }
            .min { abs($0.date.timeIntervalSince(rawSelection)) < abs($1.date.timeIntervalSince(rawSelection)) }
    }

    private var chart: some View {
        let floorKg = plot.scale.lowerKg
        return Chart {
            ForEach(plot.samples) { sample in
                AreaMark(
                    x: .value("Day", sample.date),
                    yStart: .value("Weight", floorKg),
                    yEnd: .value("Weight", sample.kg)
                )
                .interpolationMethod(.monotone)
                .foregroundStyle(areaGradient)
                .accessibilityHidden(true)

                LineMark(
                    x: .value("Day", sample.date),
                    y: .value("Weight", sample.kg)
                )
                .interpolationMethod(.monotone)
                .foregroundStyle(AppColor.accentSystem)
                .lineStyle(StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
            }

            ForEach(plot.symbolSamples) { sample in
                PointMark(
                    x: .value("Day", sample.date),
                    y: .value("Weight", sample.kg)
                )
                .foregroundStyle(AppColor.accentSystem)
                .symbolSize(Self.symbolSize)
                .opacity(plot.showsSymbols ? 1 : 0)
                .accessibilityHidden(true)
            }

            if let targetLineKg = plot.targetLineKg {
                targetMark(targetLineKg)
            }

            if let selected {
                selectionMarks(selected)
            }
        }
        .chartPlotStyle { $0.clipped() }
        .chartXScale(domain: plot.xDomain)
        .chartYScale(domain: plot.scale.domain)
        .chartXSelection(value: $rawSelection)
        .chartXAxis { xAxis }
        .chartYAxis { yAxis }
        .chartOverlay { proxy in calloutOverlay(proxy) }
    }

    private var areaGradient: LinearGradient {
        LinearGradient(
            colors: [AppColor.chartWeightFill, AppColor.chartWeightFill.opacity(0)],
            startPoint: .top,
            endPoint: .bottom
        )
    }

    private func targetMark(_ kg: Double) -> some ChartContent {
        RuleMark(y: .value("Target", kg))
            .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
            .foregroundStyle(AppColor.textTertiary)
            .annotation(
                position: .top,
                alignment: .leading,
                spacing: 2,
                overflowResolution: .init(x: .fit(to: .chart), y: .disabled)
            ) {
                Text("Target")
                    .font(AppFont.caption2)
                    .foregroundStyle(AppColor.textTertiary)
                    .padding(.leading, 2)
            }
    }

    @ChartContentBuilder
    private func selectionMarks(_ sample: WeightSample) -> some ChartContent {
        RuleMark(x: .value("Selected", sample.date))
            .lineStyle(StrokeStyle(lineWidth: 1))
            .foregroundStyle(AppColor.separator)
            .zIndex(-1)

        PointMark(
            x: .value("Day", sample.date),
            y: .value("Weight", sample.kg)
        )
        .foregroundStyle(AppColor.accentSystem)
        .symbolSize(Self.selectionSymbolSize)
    }

    private func calloutOverlay(_ proxy: ChartProxy) -> some View {
        GeometryReader { geometry in
            if let selected, let anchor = proxy.plotFrame {
                let plot = geometry[anchor]
                callout(selected)
                    .position(
                        x: calloutCenterX(for: selected, proxy: proxy, plot: plot),
                        y: plot.minY - Self.calloutBandHeight + Self.calloutTopInset + Self.calloutHeight / 2
                    )
            }
        }
        .allowsHitTesting(false)
    }

    private func callout(_ sample: WeightSample) -> some View {
        VStack(alignment: .center, spacing: 1) {
            Text(AppCalendar.formatted(sample.day, format: "d MMM"))
                .font(AppFont.caption2)
                .foregroundStyle(AppColor.textSecondary)
            Text(Quantity.kilograms(sample.kg))
                .font(AppFont.rowTitle)
                .foregroundStyle(AppColor.textPrimary)
        }
        .lineLimit(1)
        .frame(width: Self.calloutWidth, height: Self.calloutHeight)
        .glassSurfaceBackground(radius: Radius.searchRow)
        .transition(
            .opacity.animation(AppMotion.ease(duration: AppMotion.Duration.weightScrubCallout))
        )
    }

    private func calloutCenterX(for sample: WeightSample, proxy: ChartProxy, plot: CGRect) -> CGFloat {
        let half = Self.calloutWidth / 2
        let anchored = plot.minX + (proxy.position(forX: sample.date) ?? plot.width / 2)
        guard plot.width > Self.calloutWidth else { return plot.midX }
        return min(max(anchored, plot.minX + half), plot.maxX - half)
    }

    private var xAxis: some AxisContent {
        AxisMarks(values: plot.axis.labels) { value in
            AxisValueLabel {
                if let date = value.as(Date.self) {
                    Text(axisLabel(for: date))
                        .font(AppFont.caption2)
                        .foregroundStyle(AppColor.textTertiary)
                }
            }
        }
    }

    private var yAxis: some AxisContent {
        AxisMarks(position: .trailing, values: plot.scale.ticksKg) { value in
            AxisGridLine()
                .foregroundStyle(AppColor.separator)
            AxisValueLabel {
                if let kg = value.as(Double.self) {
                    Text(DecimalText.shown(MacroFormat.decimal(kg, precision: plot.scale.tickPrecision)))
                        .font(AppFont.caption2)
                        .foregroundStyle(AppColor.textTertiary)
                }
            }
        }
    }

    private var emptyPlate: some View {
        VStack(spacing: 4) {
            RoundedRectangle(cornerRadius: Self.emptyGlyphRadius, style: .continuous)
                .fill(AppColor.accentTint)
                .frame(width: Self.emptyGlyphSide, height: Self.emptyGlyphSide)
                .overlay(
                    Image(systemName: "figure")
                        .font(.system(size: 30, weight: .medium))
                        .foregroundStyle(AppColor.accentSystem)
                )
                .padding(.bottom, 12)
            Text("No weight logged yet")
                .font(AppFont.headline)
                .kerning(-0.43)
                .foregroundStyle(AppColor.textPrimary)
            Text("Log today's weight to start your trend.")
                .font(AppFont.secondaryNote)
                .kerning(-0.08)
                .foregroundStyle(AppColor.textSecondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 240)
        }
        .frame(maxWidth: .infinity)
        .frame(height: plotHeight)
    }

    private var hint: LocalizedStringKey? {
        guard plot.visible.count == 1 else { return nil }
        return plot.samples.count == 1
            ? "Weigh in for a few days to see a trend"
            : "Only one entry in this period"
    }

    private func hintLabel(_ text: LocalizedStringKey) -> some View {
        Text(text)
            .font(AppFont.footnote)
            .foregroundStyle(AppColor.textSecondary)
            .multilineTextAlignment(.center)
            .padding(.horizontal, 12)
            .allowsHitTesting(false)
    }

    private func axisLabel(for date: Date) -> String {
        switch plot.axis.unit {
        case .day: date.formatted(.dateTime.day().month(.abbreviated))
        case .month where plot.axis.showsYear: date.formatted(.dateTime.month(.abbreviated).year())
        case .month: date.formatted(.dateTime.month(.abbreviated))
        }
    }
}
