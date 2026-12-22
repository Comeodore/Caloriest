import SwiftUI

struct MacroDetail: View {

    let label: String
    let color: Color
    let consumed: Double?
    let goalGrams: Double
    var goalPending: Bool = false

    private var balance: DayBalance {
        DayBalance(eaten: consumed ?? 0, goal: goalPending ? 0 : goalGrams)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            dotLabelRow
            valueRow
                .padding(.top, 4)
            progressBar
                .padding(.top, 7)
            if balance.isOver {
                Text("\(MacroFormat.grams(balance.amount)) g over")
                    .font(AppFont.caption2)
                    .monospacedDigit()
                    .foregroundStyle(AppColor.textSecondary)
                    .padding(.top, 5)
                    .transition(.opacity)
            }
        }
        .animation(AppMotion.ease(duration: AppMotion.Duration.segmentedThumb), value: balance.isOver)
    }

    private var dotLabelRow: some View {
        HStack(spacing: 6) {
            Circle()
                .fill(color)
                .frame(width: 8, height: 8)
            Text(label.uppercased())
                .font(AppFont.eyebrow)
                .kerning(0.4)
                .foregroundStyle(AppColor.textSecondary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
    }

    private var valueRow: some View {
        HStack(alignment: .firstTextBaseline, spacing: 3) {
            AnimatedNumber(
                value: balance.eaten,
                animation: AppMotion.countTweenShort,
                font: Font.system(size: 17, weight: .bold, design: .rounded),
                color: AppColor.textPrimary,
                kerning: -0.4
            ) { MacroFormat.grams($0).formatted() }
            Text("of \(MacroFormat.grams(goalGrams)) g")
                .font(.system(size: 12, weight: .medium))
                .kerning(-0.08)
                .foregroundStyle(AppColor.textSecondary)
                .redacted(reason: goalPending ? .placeholder : [])
                .animation(AppMotion.ease(duration: AppMotion.Duration.backdropFade), value: goalPending)
        }
        .lineLimit(1)
        .minimumScaleFactor(0.7)
    }

    private var progressBar: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(AppColor.bgTint)
                Capsule()
                    .fill(color)
                    .frame(width: proxy.size.width * balance.fillFraction)
                Rectangle()
                    .fill(AppColor.ringOverflow)
                    .frame(width: proxy.size.width * (1 - balance.goalShareOfEaten))
                    .frame(maxWidth: .infinity, alignment: .trailing)
            }
            .clipShape(Capsule())
            .animation(AppMotion.ease(duration: AppMotion.Duration.macroBarFill), value: balance)
        }
        .frame(height: 4)
        .padding(.trailing, 12)
    }
}
