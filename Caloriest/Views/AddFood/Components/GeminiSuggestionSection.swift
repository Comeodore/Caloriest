import SwiftUI

struct GeminiSuggestionSection: View {

    private static let outerRadius: CGFloat = 16
    private static let innerRadius: CGFloat = 14.6
    private static let borderWidth: CGFloat = 1.4

    private static let fadeSwap: AnyTransition = .opacity
        .animation(AppMotion.ease(duration: AppMotion.Duration.geminiHeaderIn))
    private static let headerIn = AnyTransition.opacity
        .combined(with: .offset(y: 7))
        .animation(AppMotion.geminiHeaderIn)

    let state: AISuggestionState
    let onSelect: (SelectedFood) -> Void
    let onAsk: () -> Void
    let onCancel: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if case .loaded = state {
                GeminiEstimateLabel()
                    .padding(.horizontal, 4)
                    .padding(.bottom, 7)
                    .transition(reduceMotion ? Self.fadeSwap : Self.headerIn)
            }
            container
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .compositingGroup()
        .animation(AppMotion.ease(duration: AppMotion.Duration.geminiPhase), value: state)
    }

    private var isLoading: Bool {
        state == .loading
    }

    private var messageText: String? {
        switch state {
        case .notFound:
            String(localized: "Gemini has no estimate for this. Try other words.")
        case let .failed(error):
            error.message
        case .idle, .gated, .loading, .loaded:
            nil
        }
    }

    private var container: some View {
        ZStack {
            phaseContent
        }
        .frame(maxWidth: .infinity)
        .background(
            RoundedRectangle(cornerRadius: Self.innerRadius, style: .continuous)
                .fill(AppColor.bgBase.opacity(0.93))
        )
        .clipShape(RoundedRectangle(cornerRadius: Self.innerRadius, style: .continuous))
        .padding(Self.borderWidth)
        .background(border)
        .clipShape(RoundedRectangle(cornerRadius: Self.outerRadius, style: .continuous))
    }

    @ViewBuilder
    private var phaseContent: some View {
        switch state {
        case .idle, .gated:
            ctaButton
                .transition(Self.fadeSwap)
        case .loading:
            VStack(spacing: 0) {
                skeletonRow
                waitRow
            }
            .transition(Self.fadeSwap)
        case let .loaded(food):
            resultRow(food)
                .transition(Self.fadeSwap)
        case .notFound, .failed:
            messageRow
                .transition(Self.fadeSwap)
        }
    }

    private var border: some View {
        ZStack {
            RoundedRectangle(cornerRadius: Self.outerRadius, style: .continuous)
                .fill(GeminiGradient.linear)
            if isLoading, !reduceMotion {
                TimelineView(.animation) { context in
                    RoundedRectangle(cornerRadius: Self.outerRadius, style: .continuous)
                        .fill(GeminiGradient.conic(angle: GeminiGradient.spinAngle(at: context.date)))
                }
                .transition(Self.fadeSwap)
            }
        }
    }

    private var ctaButton: some View {
        Button(action: onAsk) {
            HStack(spacing: 7) {
                GeminiSparkle(size: 15)
                Text("Estimate with Gemini")
                    .font(.system(size: 14.5, weight: .semibold))
                    .kerning(-0.15)
                    .foregroundStyle(AppColor.textPrimary)
            }
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 14)
            .padding(.vertical, 13)
            .contentShape(Rectangle())
        }
        .buttonStyle(GeminiCTAPressStyle())
    }

    private var skeletonRow: some View {
        TimelineView(.animation(minimumInterval: nil, paused: reduceMotion)) { context in
            let progress = reduceMotion
                ? nil
                : ShimmerTiming.progress(at: context.date.timeIntervalSinceReferenceDate)
            HStack(alignment: .center, spacing: 10) {
                skeletonAvatar
                VStack(alignment: .leading, spacing: 6) {
                    skeletonBar(width: 150, height: 11, progress: progress)
                    skeletonBar(width: 85, height: 9, progress: progress)
                }
                Spacer(minLength: 0)
                skeletonBar(width: 54, height: 9, progress: progress)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
        }
    }

    private var waitRow: some View {
        HStack(spacing: 10) {
            note(Text("Usually takes about 15 seconds"))
                .frame(maxWidth: .infinity, alignment: .leading)
            textButton("Cancel", action: onCancel)
        }
        .padding(.horizontal, 14)
        .overlay(alignment: .top) { HairlineSeparator() }
    }

    private var skeletonAvatar: some View {
        RoundedRectangle(cornerRadius: 12, style: .continuous)
            .fill(AppColor.bgTint)
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(AppColor.geminiGradPurple.opacity(0.08))
            )
            .frame(width: 48, height: 48)
    }

    private func skeletonBar(width: CGFloat, height: CGFloat, progress: Double?) -> some View {
        ZStack {
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .fill(AppColor.bgTint)
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .fill(AppColor.geminiGradPurple.opacity(0.1))
            if let progress {
                sweepBand(progress: progress)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
        .frame(width: width, height: height)
    }

    private func sweepBand(progress: Double) -> some View {
        GeometryReader { geometry in
            let width = geometry.size.width
            LinearGradient(
                colors: [
                    AppColor.geminiGradBlue.opacity(0),
                    AppColor.geminiGradBlue.opacity(0.22),
                    AppColor.geminiGradRose.opacity(0)
                ],
                startPoint: .leading,
                endPoint: .trailing
            )
            .frame(width: ShimmerTiming.bandWidth(containerWidth: width))
            .offset(x: ShimmerTiming.bandOffset(progress: progress, containerWidth: width))
        }
    }

    private func resultRow(_ food: SelectedFood) -> some View {
        FoodRowDisplay(
            name: food.name,
            details: ProductFacts.joined(
                food.brand,
                ProductFacts.serving(food.defaultServingG, kcalPer100: food.per100g.kcal, isLiquid: food.isLiquid)
            ),
            kcalPer100g: food.per100g.kcal,
            isLiquid: food.isLiquid,
            imageURL: food.imageURL,
            emoji: food.emoji
        ) {
            onSelect(food)
        }
    }

    @ViewBuilder
    private var messageRow: some View {
        if let messageText {
            HStack(spacing: 10) {
                note(Text(messageText.sentencePerLine))
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                if case .failed = state {
                    textButton("Try again", action: onAsk)
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 4)
            .frame(minHeight: 44)
            .id(messageText)
        }
    }

    private func note(_ text: Text) -> some View {
        text
            .font(.system(size: 13.5))
            .kerning(-0.08)
            .foregroundStyle(AppColor.textSecondary)
    }

    private func textButton(_ title: LocalizedStringKey, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(AppFont.chipLabel)
                .foregroundStyle(AppColor.accentSystem)
                .frame(minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

private struct GeminiCTAPressStyle: ButtonStyle {

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .pressTransform(
                isPressed: configuration.isPressed,
                restingOpacity: 1.0,
                pressedOpacity: 1.0,
                pressedScale: 0.97,
                duration: AppMotion.Duration.geminiCtaPress
            )
    }
}
