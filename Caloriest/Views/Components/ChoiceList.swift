import SwiftUI

struct ChoiceOption<Value: Hashable>: Identifiable {

    let value: Value
    let title: String
    var detail: String?
    var symbol: String?

    var id: Value {
        value
    }
}

struct ChoiceList<Value: Hashable>: View {

    let options: [ChoiceOption<Value>]
    @Binding var selection: Value?

    var body: some View {
        OnbBento {
            VStack(spacing: 0) {
                ForEach(Array(options.enumerated()), id: \.element.id) { index, option in
                    if index > 0 {
                        HairlineSeparator()
                    }
                    ChoiceRow(option: option, isOn: selection == option.value) {
                        selection = option.value
                    }
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: Radius.card, style: .continuous))
        }
        .sensoryFeedback(.selection, trigger: selection)
    }
}

private struct ChoiceRow<Value: Hashable>: View {

    let option: ChoiceOption<Value>
    let isOn: Bool
    let onTap: () -> Void

    @State private var timesChosen: Int = 0

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 14) {
                if let symbol = option.symbol {
                    Image(systemName: symbol)
                        .font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(isOn ? AppColor.textOnAccent : AppColor.Onb.textSec)
                        .symbolEffect(.bounce, value: timesChosen)
                        .frame(width: 38, height: 38)
                        .background(isOn ? AppColor.accentCta : AppColor.Onb.tint, in: Circle())
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(option.title)
                        .font(AppFont.headline)
                        .foregroundStyle(AppColor.Onb.text)
                    if let detail = option.detail {
                        Text(detail)
                            .font(AppFont.footnote)
                            .foregroundStyle(AppColor.Onb.textSec)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: "checkmark")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(AppColor.Onb.accent)
                    .opacity(isOn ? 1 : 0)
                    .scaleEffect(isOn ? 1 : 0.6)
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 12)
            .frame(minHeight: 56)
            .contentShape(Rectangle())
            .animation(AppMotion.ease(duration: AppMotion.Duration.segmentedThumb), value: isOn)
        }
        .buttonStyle(.rowHighlight)
        .onChange(of: isOn) { _, isOn in
            if isOn { timesChosen += 1 }
        }
    }
}

extension ChoiceOption where Value == Sex {

    static var all: [ChoiceOption<Sex>] {
        [Sex.male, .female, .preferNotToSay].map { ChoiceOption(value: $0, title: $0.title) }
    }
}

extension ChoiceOption where Value == ActivityLevel {

    static var all: [ChoiceOption<ActivityLevel>] {
        [
            ChoiceOption(
                value: .sedentary,
                title: ActivityLevel.sedentary.title,
                detail: String(localized: "Office job, mostly sitting"),
                symbol: "laptopcomputer"
            ),
            ChoiceOption(
                value: .light,
                title: ActivityLevel.light.title,
                detail: String(localized: "Standing or walking part of the day"),
                symbol: "figure.walk"
            ),
            ChoiceOption(
                value: .moderate,
                title: ActivityLevel.moderate.title,
                detail: String(localized: "Walks daily, 2–3 workouts a week"),
                symbol: "figure.hiking"
            ),
            ChoiceOption(
                value: .active,
                title: ActivityLevel.active.title,
                detail: String(localized: "Manual work or 4–5 workouts a week"),
                symbol: "figure.run"
            ),
            ChoiceOption(
                value: .veryActive,
                title: ActivityLevel.veryActive.title,
                detail: String(localized: "Heavy training or athletic job"),
                symbol: "figure.strengthtraining.traditional"
            )
        ]
    }
}

extension ChoiceOption where Value == Goal {

    static var all: [ChoiceOption<Goal>] {
        [
            ChoiceOption(
                value: .lose,
                title: Goal.lose.title,
                detail: String(localized: "Eat a little less than you burn"),
                symbol: "arrow.down.right"
            ),
            ChoiceOption(
                value: .maintain,
                title: Goal.maintain.title,
                detail: String(localized: "Eat as much as you burn"),
                symbol: "equal"
            ),
            ChoiceOption(
                value: .gain,
                title: Goal.gain.title,
                detail: String(localized: "Eat a little more than you burn"),
                symbol: "arrow.up.right"
            )
        ]
    }
}
