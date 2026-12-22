import SwiftUI

struct OnbPaceCard: View {

    private static let dotSize: CGFloat = 10
    private static let thumbSize: CGFloat = 26
    private static let trackHeight: CGFloat = 44

    let draft: OnboardingDraftViewModel
    var showsForecast: Bool = true

    @State private var dragStart: CGFloat?

    private var endsWithSlider: Bool {
        !showsForecast && !draft.cannotLoseSafely
    }

    private var stops: [PaceOption] {
        draft.paceStops
    }

    private var activeIndex: Int {
        stops.firstIndex { $0 == draft.activePace } ?? 0
    }

    var body: some View {
        OnbBento {
            VStack(alignment: .leading, spacing: 0) {
                header

                track
                    .padding(.top, 8)

                stopLabels

                if showsForecast {
                    forecast
                } else if draft.cannotLoseSafely {
                    note(OnbForecastLines.cannotLoseSafelyText)
                }
            }
            .padding(.horizontal, 18)
            .padding(.top, 16)
            .padding(.bottom, endsWithSlider ? 0 : 18)
        }
    }

    @ViewBuilder
    private var forecast: some View {
        OnbForecastLines(draft: draft)
            .padding(.top, 10)

        if let active = draft.activePace {
            note(active.description)
        }
    }

    private func note(_ text: String) -> some View {
        Text(text)
            .font(AppFont.footnote)
            .foregroundStyle(AppColor.Onb.textSec)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentTransition(.opacity)
            .padding(.top, 10)
    }

    private var header: some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Text(draft.paceFraction.formatted(.percent.precision(.fractionLength(0))))
                .font(AppFont.paceBig)
                .foregroundStyle(AppColor.Onb.text)
                .contentTransition(.numericText())

            Text(draft.goal == .gain ? "more than you burn" : "less than you burn")
                .font(AppFont.chipLabel)
                .foregroundStyle(AppColor.Onb.textSec)
                .fixedSize(horizontal: false, vertical: true)

            Spacer(minLength: 8)

            if let active = draft.activePace {
                Text(active.label)
                    .font(AppFont.chipLabel.weight(.semibold))
                    .foregroundStyle(AppColor.Onb.accent)
                    .multilineTextAlignment(.trailing)
                    .contentTransition(.opacity)
            }
        }
    }

    private var track: some View {
        GeometryReader { geo in
            let inset = Self.dotSize / 2
            let width = max(geo.size.width - Self.dotSize, 0)
            let fill = stops.count > 1 ? width * CGFloat(activeIndex) / CGFloat(stops.count - 1) : 0

            ZStack(alignment: .leading) {
                Capsule()
                    .fill(AppColor.Onb.tint)
                    .frame(height: 3)

                Capsule()
                    .fill(AppColor.Onb.accent)
                    .frame(width: fill, height: 3)
                    .offset(x: inset)

                HStack(spacing: 0) {
                    ForEach(Array(stops.enumerated()), id: \.element.fraction) { index, _ in
                        if index > 0 { Spacer(minLength: 0) }
                        Circle()
                            .fill(index <= activeIndex ? AppColor.Onb.accent : AppColor.Onb.tintStrong)
                            .frame(width: Self.dotSize, height: Self.dotSize)
                    }
                }

                Circle()
                    .fill(Color.white)
                    .frame(width: Self.thumbSize, height: Self.thumbSize)
                    .shadow(color: Color.black.opacity(0.18), radius: 3, x: 0, y: 2)
                    .offset(x: inset + fill - Self.thumbSize / 2)
            }
            .frame(height: geo.size.height)
            .contentShape(Rectangle())
            .overlay {
                RowSwipeRecognizer(
                    onChanged: { translation in
                        let start = dragStart ?? fill
                        dragStart = start
                        select(nearest: start + translation, in: width)
                    },
                    onEnded: { _, _ in dragStart = nil }
                )
            }
            .onTapGesture { select(nearest: $0.x - inset, in: width) }
        }
        .frame(height: Self.trackHeight)
    }

    private var stopLabels: some View {
        HStack(spacing: 0) {
            ForEach(Array(stops.enumerated()), id: \.element.fraction) { index, stop in
                if index > 0 { Spacer(minLength: 0) }
                Button { select(stop) } label: {
                    Text(stop.fraction.formatted(.percent.precision(.fractionLength(0))))
                        .font(index == activeIndex ? AppFont.eyebrow : AppFont.caption2)
                        .monospacedDigit()
                        .foregroundStyle(index == activeIndex ? AppColor.Onb.text : AppColor.Onb.textSec)
                        .frame(minHeight: 32, alignment: .top)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func select(nearest x: CGFloat, in width: CGFloat) {
        guard stops.count > 1, width > 0 else { return }
        let position = min(max(x / width, 0), 1) * CGFloat(stops.count - 1)
        select(stops[Int(position.rounded())])
    }

    private func select(_ stop: PaceOption) {
        guard stop != draft.activePace else { return }
        withAnimation(AppMotion.standard(duration: 0.32)) {
            draft.paceFraction = stop.fraction
        }
    }
}
