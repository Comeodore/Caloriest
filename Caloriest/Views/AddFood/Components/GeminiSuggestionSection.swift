import SwiftUI

struct GeminiSuggestionSection: View {

    private static let outerRadius: CGFloat = 16
    private static let innerRadius: CGFloat = 14.6
    private static let borderWidth: CGFloat = 1.4

    private static let fadeSwap: AnyTransition = .opacity
        .animation(AppMotion.ease(duration: AppMotion.Duration.geminiHeaderIn))
    private static let popIn = AnyTransition.opacity
        .combined(with: .offset(y: 7))
        .combined(with: .scale(scale: 0.985))
        .animation(AppMotion.geminiPop)
    private static let headerIn = AnyTransition.opacity
        .combined(with: .offset(y: 7))
        .animation(AppMotion.geminiHeaderIn)

    let state: AISuggestionState
    var showsServing: Bool = true
    let onSelect: (SelectedFood) -> Void
    let onAsk: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let headerText {
                header(headerText)
                    .padding(.horizontal, 4)
                    .padding(.bottom, 7)
                    .transition(reduceMotion ? Self.fadeSwap : Self.headerIn)
            }
            container
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .animation(AppMotion.ease(duration: AppMotion.Duration.geminiPhase), value: state)
        .accessibilityElement(children: .contain)
    }

    private var isLoading: Bool {
        state == .loading
    }

    private var headerText: String? {
        switch state {
        case .loading:
            "Searching with Gemini…"
        case .loaded, .notFound:
            "Searched by Gemini"
        case .idle, .gated, .rateLimited, .failed:
            nil
        }
    }

    private var messageText: String? {
        switch state {
        case .notFound:
            "Gemini couldn't find this."
        case .failed:
            "Gemini is unavailable right now."
        case .rateLimited:
            "AI suggestions paused — try again later."
        case .idle, .gated, .loading, .loaded:
            nil
        }
    }

    private func header(_ text: String) -> some View {
        HStack(spacing: 6) {
            GeminiSparkle(size: 13, pulsing: isLoading)
            Text(text)
                .font(AppFont.eyebrow)
                .kerning(0.3)
                .textCase(.uppercase)
                .foregroundStyle(AppColor.textSecondary)
                .id(text)
                .transition(Self.fadeSwap)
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
            skeletonRow
                .transition(Self.fadeSwap)
        case let .loaded(food):
            resultRow(food)
                .transition(reduceMotion ? Self.fadeSwap : Self.popIn)
        case .notFound, .rateLimited, .failed:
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
                Text("Search with Gemini")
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
        .accessibilityLabel("Search with Gemini")
    }

    private var skeletonRow: some View {
        TimelineView(.animation(minimumInterval: nil, paused: reduceMotion)) { context in
            let progress = reduceMotion ? nil : ShimmerTiming.progress(
                at: context.date.timeIntervalSinceReferenceDate,
                period: AppMotion.Duration.geminiShimmerPeriod
            )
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
        .accessibilityHidden(true)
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
            brand: food.brand,
            kcalPer100g: kcalToShow(for: food),
            servingText: servingText(for: food),
            imageURL: food.imageURL,
            emoji: food.emoji
        ) {
            onSelect(food)
        }
    }

    @ViewBuilder
    private var messageRow: some View {
        if let messageText {
            Text(messageText)
                .font(.system(size: 13.5, weight: .regular))
                .kerning(-0.08)
                .foregroundStyle(AppColor.textSecondary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 14)
                .padding(.vertical, 12)
                .id(messageText)
        }
    }

    private func kcalToShow(for food: SelectedFood) -> Double {
        guard showsServing, let serving = food.defaultServingG, serving > 0 else {
            return food.per100g.kcal
        }
        return food.per100g.kcal * serving / 100.0
    }

    private func servingText(for food: SelectedFood) -> String {
        let unit = MacroFormat.unitShort(isLiquid: food.isLiquid)
        let weight = if showsServing, let serving = food.defaultServingG, serving > 0 {
            "\(MacroFormat.grams(serving)) \(unit)"
        } else {
            "100 \(unit)"
        }
        guard showsServing, let servingName = trimmed(food.servingName) else { return weight }
        return "\(servingName) · \(weight)"
    }

    private func trimmed(_ value: String?) -> String? {
        guard let value else { return nil }
        let cleaned = value.trimmingCharacters(in: .whitespacesAndNewlines)
        return cleaned.isEmpty ? nil : cleaned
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
