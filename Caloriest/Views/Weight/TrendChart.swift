import Charts
import SwiftUI

struct TrendChart: View {

    let geometry: TrendChartGeometry
    let unit: MeasureUnit
    let selected: DaySample?
    @Binding var rawSelection: Date?

    @State private var stage: Stage
    @State private var onScreen = OnScreen()

    init(geometry: TrendChartGeometry, unit: MeasureUnit, selected: DaySample?, rawSelection: Binding<Date?>) {
        self.geometry = geometry
        self.unit = unit
        self.selected = selected
        self._rawSelection = rawSelection
        self._stage = State(initialValue: Stage(settledOn: geometry))
    }

    var body: some View {
        MovingChart(
            stage: stage,
            step: stage.step,
            onScreen: onScreen,
            unit: unit,
            selected: selected,
            rawSelection: $rawSelection
        )
        .onChange(of: geometry) { old, new in
            let delay = old.points == new.points ? 0 : AppMotion.Duration.sheetClears
            withAnimation(AppMotion.weightChart.delay(delay)) {
                stage = stage.next(to: new, from: onScreen.geometry ?? old, at: onScreen.step)
            }
        }
    }
}

private struct Stage {

    let start: TrendChartGeometry
    let end: TrendChartGeometry
    let startStep: Double
    let step: Double

    init(settledOn geometry: TrendChartGeometry) {
        start = geometry
        end = geometry
        startStep = 0
        step = 0
    }

    private init(start: TrendChartGeometry, end: TrendChartGeometry, startStep: Double, step: Double) {
        self.start = start
        self.end = end
        self.startStep = startStep
        self.step = step
    }

    func next(to target: TrendChartGeometry, from shown: TrendChartGeometry, at shownStep: Double) -> Stage {
        let start = shown.start(towards: target)
        return Stage(start: start, end: target.end(from: start), startStep: shownStep, step: step + 1)
    }

    func geometry(at shownStep: Double) -> TrendChartGeometry {
        guard step > startStep else { return end }
        let fraction = (shownStep - startStep) / (step - startStep)
        return start.moved(towards: end, by: min(max(fraction, 0), 1))
    }

    var dates: ClosedRange<Date> {
        min(start.xDomain.lowerBound, end.xDomain.lowerBound)...max(start.xDomain.upperBound, end.xDomain.upperBound)
    }
}

@MainActor
private final class OnScreen {

    var geometry: TrendChartGeometry?
    var step: Double = 0

    func show(_ geometry: TrendChartGeometry, at step: Double) -> TrendChartGeometry {
        self.geometry = geometry
        self.step = step
        return geometry
    }
}

private struct MovingChart: View, Animatable {

    private static let symbolLimit: Int = 40
    private static let symbolSize: CGFloat = 24
    private static let selectionSymbolSize: CGFloat = 64
    private static let latestHaloSize: CGFloat = 240
    private static let latestHaloOpacity: Double = 0.2

    let stage: Stage
    var step: Double
    let onScreen: OnScreen
    let unit: MeasureUnit
    let selected: DaySample?
    @Binding var rawSelection: Date?

    var animatableData: Double {
        get { step }
        set { step = newValue }
    }

    var body: some View {
        chart(onScreen.show(stage.geometry(at: step), at: step))
            .transaction { $0.animation = nil }
    }

    private func chart(_ shown: TrendChartGeometry) -> some View {
        let points = shown.trimmed(to: stage.dates).points
        return Chart {
            ForEach(points) { point in
                AreaMark(
                    x: .value("Day", point.date),
                    yStart: .value("Value", shown.yDomain.lowerBound),
                    yEnd: .value("Value", point.value)
                )
                .interpolationMethod(.monotone)
                .foregroundStyle(areaGradient(shown))
                .alignsMarkStylesWithPlotArea()
                .accessibilityHidden(true)

                LineMark(
                    x: .value("Day", point.date),
                    y: .value("Value", point.value)
                )
                .interpolationMethod(.monotone)
                .foregroundStyle(AppColor.accentSystem)
                .lineStyle(StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
            }

            if shown.symbolOpacity > 0 {
                ForEach(points.suffix(Self.symbolLimit)) { point in
                    mark(point, size: Self.symbolSize)
                        .opacity(shown.symbolOpacity)
                        .accessibilityHidden(true)
                }
            }

            if let target = shown.target, shown.targetOpacity > 0 {
                targetMark(target, opacity: shown.targetOpacity)
            }

            if let latest = points.last, shown.latestOpacity > 0, selected == nil {
                mark(latest, size: Self.latestHaloSize)
                    .opacity(shown.latestOpacity * Self.latestHaloOpacity)
                    .accessibilityHidden(true)
                mark(latest, size: Self.selectionSymbolSize)
                    .opacity(shown.latestOpacity)
                    .accessibilityHidden(true)
            }

            if let selected {
                selectionMarks(selected)
            }
        }
        .chartPlotStyle { $0.clipShape(PlotWithHaloRoom()) }
        .chartXScale(domain: shown.xDomain)
        .chartYScale(domain: shown.yDomain)
        .chartXSelection(value: $rawSelection)
        .chartXAxis { xAxis(shown.shownDateLabels) }
        .chartYAxis { yAxis(shown.shownTicks, width: shown.tickWidth) }
        .chartOverlay { proxy in
            TrendChartCallout(proxy: proxy, unit: unit, sample: selected)
        }
        .sensoryFeedback(.selection, trigger: selected?.id)
    }

    private func mark(_ point: TrendChartGeometry.Point, size: CGFloat) -> some ChartContent {
        PointMark(
            x: .value("Day", point.date),
            y: .value("Value", point.value)
        )
        .foregroundStyle(AppColor.accentSystem)
        .symbolSize(size)
    }

    private func areaGradient(_ shown: TrendChartGeometry) -> LinearGradient {
        let span = shown.yDomain.upperBound - shown.yDomain.lowerBound
        return LinearGradient(
            colors: [AppColor.chartWeightFill, AppColor.chartWeightFill.opacity(0)],
            startPoint: UnitPoint(x: 0.5, y: (shown.yDomain.upperBound - shown.peak) / span),
            endPoint: .bottom
        )
    }

    private func targetMark(_ value: Double, opacity: Double) -> some ChartContent {
        RuleMark(y: .value("Target", value))
            .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
            .foregroundStyle(AppColor.textTertiary.opacity(opacity))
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
                    .opacity(opacity)
            }
    }

    @ChartContentBuilder
    private func selectionMarks(_ sample: DaySample) -> some ChartContent {
        RuleMark(x: .value("Selected", sample.date))
            .lineStyle(StrokeStyle(lineWidth: 1))
            .foregroundStyle(AppColor.separator)
            .zIndex(-1)

        PointMark(
            x: .value("Day", sample.date),
            y: .value("Value", sample.value)
        )
        .foregroundStyle(AppColor.accentSystem)
        .symbolSize(Self.selectionSymbolSize)
    }

    private func xAxis(_ labels: [TrendChartGeometry.DateLabel]) -> some AxisContent {
        AxisMarks(values: labels.map(\.date)) { value in
            AxisValueLabel(collisionResolution: .disabled) {
                if labels.indices.contains(value.index) {
                    axisText(labels[value.index].text, opacity: labels[value.index].opacity)
                }
            }
        }
    }

    private func yAxis(_ ticks: [TrendChartGeometry.Tick], width: Double) -> some AxisContent {
        AxisMarks(position: .trailing, values: ticks.map(\.value)) { value in
            let tick = ticks.indices.contains(value.index) ? ticks[value.index] : nil
            AxisGridLine()
                .foregroundStyle(AppColor.separator.opacity(tick?.opacity ?? 0))
            AxisValueLabel(collisionResolution: .disabled) {
                axisText(tick?.text ?? "", opacity: tick?.opacity ?? 0)
                    .fixedSize()
                    .frame(width: width, alignment: .leading)
            }
        }
    }

    private func axisText(_ text: String, opacity: Double) -> some View {
        Text(text)
            .font(AppFont.caption2)
            .foregroundStyle(AppColor.textTertiary)
            .opacity(opacity)
    }
}

private struct PlotWithHaloRoom: Shape {

    private static let haloRadius: CGFloat = 9

    func path(in plot: CGRect) -> Path {
        Path(CGRect(x: plot.minX, y: plot.minY, width: plot.width + Self.haloRadius, height: plot.height))
    }
}

private struct TrendChartCallout: View {

    private static let width: CGFloat = 96
    private static let height: CGFloat = 42
    private static let topInset: CGFloat = 2

    let proxy: ChartProxy
    let unit: MeasureUnit
    let sample: DaySample?

    var body: some View {
        GeometryReader { geometry in
            if let sample, let anchor = proxy.plotFrame {
                let plot = geometry[anchor]
                callout(sample)
                    .position(
                        x: centerX(for: sample, plot: plot),
                        y: plot.minY - TrendChartCard.calloutBandHeight + Self.topInset + Self.height / 2
                    )
            }
        }
        .allowsHitTesting(false)
    }

    private func callout(_ sample: DaySample) -> some View {
        VStack(alignment: .center, spacing: 1) {
            Text(AppCalendar.formatted(sample.day, format: "d MMM"))
                .font(AppFont.caption2)
                .foregroundStyle(AppColor.textSecondary)
            Text(unit.text(sample.value))
                .font(AppFont.rowTitle)
                .foregroundStyle(AppColor.textPrimary)
        }
        .lineLimit(1)
        .frame(width: Self.width, height: Self.height)
        .glassSurfaceBackground(radius: Radius.searchRow)
        .transition(
            .opacity.animation(AppMotion.ease(duration: AppMotion.Duration.weightScrubCallout))
        )
    }

    private func centerX(for sample: DaySample, plot: CGRect) -> CGFloat {
        let half = Self.width / 2
        let anchored = plot.minX + (proxy.position(forX: sample.date) ?? plot.width / 2)
        guard plot.width > Self.width else { return plot.midX }
        return min(max(anchored, plot.minX + half), plot.maxX - half)
    }
}
