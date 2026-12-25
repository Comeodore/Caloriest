import SwiftUI

struct WeightJourneyCard: View {

    private static let barHeight: CGFloat = 8

    let journey: WeightJourney
    let remainingKg: Double

    var body: some View {
        GlassSurface(padding: 16) {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(changeText)
                        .font(AppFont.headline)
                        .foregroundStyle(AppColor.textPrimary)
                        .contentTransition(.numericText(value: journey.changeKg))
                    Spacer(minLength: 8)
                    Text("\(Quantity.kilograms(remainingKg)) to go")
                        .font(AppFont.subhead)
                        .foregroundStyle(AppColor.textSecondary)
                        .contentTransition(.numericText(value: remainingKg))
                }
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                bar
                HStack(spacing: 8) {
                    Text("Start \(Quantity.kilograms(journey.startKg))")
                    Spacer(minLength: 8)
                    Text("Target \(Quantity.kilograms(journey.targetKg))")
                }
                .font(AppFont.caption1)
                .foregroundStyle(AppColor.textSecondary)
                .monospacedDigit()
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .animation(AppMotion.ease(duration: AppMotion.Duration.macroBarFill), value: journey)
    }

    private var bar: some View {
        Capsule()
            .fill(AppColor.accentTint)
            .frame(height: Self.barHeight)
            .overlay(alignment: .leading) {
                GeometryReader { proxy in
                    Capsule()
                        .fill(AppColor.accentSystem)
                        .frame(width: max(Self.barHeight, proxy.size.width * journey.fraction))
                }
            }
    }

    private var changeText: String {
        let amount = Quantity.kilograms(abs(journey.changeKg))
        guard Quantity.number(abs(journey.changeKg)) != Quantity.number(0) else {
            return String(localized: "At your start weight")
        }
        return journey.changeKg < 0
            ? String(localized: "\(amount) down")
            : String(localized: "\(amount) up")
    }
}
