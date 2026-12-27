import Charts
import SwiftUI

struct WeightTrendChart: View {

    let geometry: WeightChartGeometry
    let selected: WeightSample?
    @Binding var rawSelection: Date?

    @State private var stage: Stage
    @State private var onScreen = OnScreen()

    init(geometry: WeightChartGeometry, selected: WeightSample?, rawSelection: Binding<Date?>) {
        self.geometry = geometry
        self.selected = selected
        self._rawSelection = rawSelection
        self._stage = State(initialValue: Stage(settledOn: geometry))
    }

    var body: some View {
        MovingChart(
            stage: stage,
            step: stage.step,
            onScreen: onScreen,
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

    let start: WeightChartGeometry
    let end: WeightChartGeometry
    let startStep: Double
    let step: Double

    init(settledOn geometry: WeightChartGeometry) {
        start = geometry
        end = geometry
        startStep = 0
        step = 0
    }

    private init(start: WeightChartGeometry, end: WeightChartGeometry, startStep: Double, step: Double) {
        self.start = start
        self.end = end
        self.startStep = startStep
        self.step = step
    }

    func next(to target: WeightChartGeometry, from shown: WeightChartGeometry, at shownStep: Double) -> Stage {
        let start = shown.start(towards: target)
        return Stage(start: start, end: target.end(from: start), startStep: shownStep, step: step + 1)
    }

    func geometry(at shownStep: Double) -> WeightChartGeometry {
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

    var geometry: WeightChartGeometry?
    var step: Double = 0

    func show(_ geometry: WeightChartGeometry, at step: Double) -> WeightChartGeometry {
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
    let selected: WeightSample?
    @Binding var rawSelection: Date?

    var animatableData: Double {
        get { step }
        set { step = newValue }
    }

    var body: some View {
        chart(onScreen.show(stage.geometry(at: step), at: step))
            .transaction { $0.animation = nil }
    }

    private func chart(_ shown: WeightChartGeometry) -> some View {
        let points = shown.trimmed(to: stage.dates).points
        return Chart {
            ForEach(points) { point in
                AreaMark(
                    x: .value("Day", point.date),
                    yStart: .value("Weight", shown.yDomain.lowerBound),
                    yEnd: .value("Weight", point.kg)
                )
                .interpolationMethod(.monotone)
                .foregroundStyle(areaGradient(shown))
                .alignsMarkStylesWithPlotArea()
                .accessibilityHidden(true)

                LineMark(
                    x: .value("Day", point.date),
                    y: .value("Weight", point.kg)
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

            if let targetKg = shown.targetKg, shown.targetOpacity > 0 {
                targetMark(targetKg, opacity: shown.targetOpacity)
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
            WeightChartCallout(proxy: proxy, sample: selected)
        }
        .sensoryFeedback(.selection, trigger: selected?.id)
    }

    private func mark(_ point: WeightChartGeometry.Point, size: CGFloat) -> some ChartContent {
        PointMark(
            x: .value("Day", point.date),
            y: .value("Weight", point.kg)
        )
        .foregroundStyle(AppColor.accentSystem)
        .symbolSize(size)
    }

    private func areaGradient(_ shown: WeightChartGeometry) -> LinearGradient {
        let span = shown.yDomain.upperBound - shown.yDomain.lowerBound
        return LinearGradient(
            colors: [AppColor.chartWeightFill, AppColor.chartWeightFill.opacity(0)],
            startPoint: UnitPoint(x: 0.5, y: (shown.yDomain.upperBound - shown.peakKg) / span),
            endPoint: .bottom
        )
    }

    private func targetMark(_ kg: Double, opacity: Double) -> some ChartContent {
        RuleMark(y: .value("Target", kg))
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

    private func xAxis(_ labels: [WeightChartGeometry.DateLabel]) -> some AxisContent {
        AxisMarks(values: labels.map(\.date)) { value in
            AxisValueLabel(collisionResolution: .disabled) {
                if labels.indices.contains(value.index) {
                    axisText(labels[value.index].text, opacity: labels[value.index].opacity)
                }
            }
        }
    }

    private func yAxis(_ ticks: [WeightChartGeometry.Tick], width: Double) -> some AxisContent {
        AxisMarks(position: .trailing, values: ticks.map(\.kg)) { value in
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

private struct WeightChartCallout: View {

    private static let width: CGFloat = 96
    private static let height: CGFloat = 42
    private static let topInset: CGFloat = 2

    let proxy: ChartProxy
    let sample: WeightSample?

    var body: some View {
        GeometryReader { geometry in
            if let sample, let anchor = proxy.plotFrame {
                let plot = geometry[anchor]
                callout(sample)
                    .position(
                        x: centerX(for: sample, plot: plot),
                        y: plot.minY - WeightChartCard.calloutBandHeight + Self.topInset + Self.height / 2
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
        .frame(width: Self.width, height: Self.height)
        .glassSurfaceBackground(radius: Radius.searchRow)
        .transition(
            .opacity.animation(AppMotion.ease(duration: AppMotion.Duration.weightScrubCallout))
        )
    }

    private func centerX(for sample: WeightSample, plot: CGRect) -> CGFloat {
        let half = Self.width / 2
        let anchored = plot.minX + (proxy.position(forX: sample.date) ?? plot.width / 2)
        guard plot.width > Self.width else { return plot.midX }
        return min(max(anchored, plot.minX + half), plot.maxX - half)
    }
}
