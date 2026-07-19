import SwiftUI

struct GeminiSuggestionSection: View {

    private static let reassuranceDelay: Duration = .milliseconds(400)

    let state: AISuggestionState
    var headerTitle: String = "Searched by Gemini"
    var showsServing: Bool = true
    let onSelect: (SelectedFood) -> Void
    let onAsk: () -> Void

    @State private var reassuranceVisible = false

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            header
            ZStack {
                if case let .loaded(food) = state {
                    resultCard(food)
                        .transition(.opacity)
                } else {
                    backdropCard
                        .transition(.opacity)
                }
            }
            .animation(AppMotion.ease(duration: 0.32), value: isLoaded)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .contain)
    }

    private var header: some View {
        HStack(spacing: 6) {
            Image("GeminiSpark")
                .resizable()
                .interpolation(.high)
                .scaledToFit()
                .frame(width: 15, height: 15)
            Text(headerTitle)
                .font(AppFont.eyebrow)
                .kerning(0.3)
                .textCase(.uppercase)
                .foregroundStyle(AppColor.textSecondary)
        }
    }

    private var isLoaded: Bool {
        if case .loaded = state { return true }
        return false
    }

    private var isLoading: Bool {
        state == .loading
    }

    private var isGated: Bool {
        state == .gated
    }

    private var overlayText: String? {
        switch state {
        case .loading:
            reassuranceVisible ? "Gemini is preparing results — about 10 seconds" : nil
        case .notFound:
            "Gemini couldn't find this."
        case .failed:
            "Gemini is unavailable right now."
        case .rateLimited:
            "AI suggestions paused — try again later."
        case .idle, .gated, .loaded:
            nil
        }
    }

    private var backdropBlur: CGFloat {
        isLoading ? 2 : 7
    }

    private var backdropCard: some View {
        skeletonCard
            .modifier(ConditionalShimmer(active: isLoading))
            .blur(radius: backdropBlur)
            .overlay {
                RoundedRectangle(cornerRadius: Radius.listGroupCard, style: .continuous)
                    .fill(AppColor.bgBase.opacity(isLoading ? 0.18 : 0.35))
            }
            .overlay {
                if let overlayText {
                    Text(overlayText)
                        .font(AppFont.footnote)
                        .foregroundStyle(AppColor.textSecondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 16)
                        .id(overlayText)
                        .transition(.opacity)
                }
            }
            .overlay {
                if isGated {
                    askButton
                        .transition(.opacity)
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: Radius.listGroupCard, style: .continuous))
            .animation(AppMotion.ease(duration: 0.3), value: overlayText)
            .animation(AppMotion.ease(duration: 0.32), value: isLoading)
            .animation(AppMotion.ease(duration: 0.3), value: isGated)
            .accessibilityElement(children: .contain)
            .task(id: isLoading) { await scheduleReassurance() }
    }

    private var askButton: some View {
        Button(action: onAsk) {
            HStack(spacing: 6) {
                Image("GeminiSpark")
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
                    .frame(width: 14, height: 14)
                Text("Search with Gemini")
                    .font(AppFont.inlineBadge)
                    .kerning(-0.08)
                    .foregroundStyle(AppColor.textPrimary)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .background(
                Capsule(style: .continuous)
                    .fill(AppColor.bgElevated)
            )
            .overlay(
                Capsule(style: .continuous)
                    .strokeBorder(AppColor.borderGlass, lineWidth: 1)
            )
            .contentShape(Capsule(style: .continuous))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Search with Gemini")
    }

    private var skeletonCard: some View {
        GlassSurface(radius: Radius.listGroupCard, padding: 0, alignment: .leading) {
            HStack(spacing: 10) {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(AppColor.bgTint)
                    .frame(width: 48, height: 48)
                VStack(alignment: .leading, spacing: 6) {
                    RoundedRectangle(cornerRadius: 4, style: .continuous)
                        .fill(AppColor.bgTint)
                        .frame(width: 140, height: 12)
                    RoundedRectangle(cornerRadius: 4, style: .continuous)
                        .fill(AppColor.bgTint)
                        .frame(width: 90, height: 10)
                }
                Spacer(minLength: 0)
                RoundedRectangle(cornerRadius: 4, style: .continuous)
                    .fill(AppColor.bgTint)
                    .frame(width: 40, height: 14)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
        }
    }

    private func scheduleReassurance() async {
        guard isLoading else {
            reassuranceVisible = false
            return
        }
        reassuranceVisible = false
        try? await Task.sleep(for: Self.reassuranceDelay)
        guard !Task.isCancelled, isLoading else { return }
        reassuranceVisible = true
    }

    private func resultCard(_ food: SelectedFood) -> some View {
        GlassSurface(radius: Radius.listGroupCard, padding: 0, alignment: .leading) {
            Button {
                onSelect(food)
            } label: {
                HStack(alignment: .center, spacing: 10) {
                    FoodEmojiChip(imageURL: food.imageURL, emoji: food.emoji)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(food.name)
                            .font(AppFont.rowTitle)
                            .kerning(-0.24)
                            .foregroundStyle(AppColor.textPrimary)
                            .lineLimit(1)
                            .truncationMode(.tail)
                        Text(subtitle(for: food))
                            .font(AppFont.caption1.monospacedDigit())
                            .foregroundStyle(AppColor.textSecondary)
                            .lineLimit(1)
                            .truncationMode(.tail)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    KcalValueLabel(value: KcalFormat.plain(kcalToShow(for: food)))
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
        .accessibilityElement(children: .contain)
    }

    private func kcalToShow(for food: SelectedFood) -> Double {
        guard showsServing, let serving = food.defaultServingG, serving > 0 else {
            return food.per100g.kcal
        }
        return food.per100g.kcal * serving / 100.0
    }

    private func subtitle(for food: SelectedFood) -> String {
        let unit = MacroFormat.unitShort(isLiquid: food.isLiquid)
        let weight = if showsServing, let serving = food.defaultServingG, serving > 0 {
            "\(MacroFormat.grams(serving)) \(unit)"
        } else {
            "100 \(unit)"
        }
        let parts: [String?] = [
            trimmed(food.brand),
            showsServing ? trimmed(food.servingName) : nil,
            weight
        ]
        return parts.compactMap(\.self).joined(separator: " · ")
    }

    private func trimmed(_ value: String?) -> String? {
        guard let value else { return nil }
        let cleaned = value.trimmingCharacters(in: .whitespacesAndNewlines)
        return cleaned.isEmpty ? nil : cleaned
    }
}
