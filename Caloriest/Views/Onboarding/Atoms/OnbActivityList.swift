import SwiftUI

struct OnbActivityList: View {

    private static let rows: [ActivityRowSpec] = [
        ActivityRowSpec(level: .sedentary, example: "Office job, mostly sitting"),
        ActivityRowSpec(level: .light, example: "Standing or walking part of the day"),
        ActivityRowSpec(level: .moderate, example: "Walks daily, 2–3 workouts a week"),
        ActivityRowSpec(level: .active, example: "Manual work or 4–5 workouts a week"),
        ActivityRowSpec(level: .veryActive, example: "Heavy training or athletic job")
    ]

    @Binding var selection: ActivityLevel?

    @Environment(\.displayScale) private var displayScale

    var body: some View {
        OnbBento {
            VStack(alignment: .leading, spacing: 0) {
                ForEach(Array(Self.rows.enumerated()), id: \.element.level) { index, spec in
                    if index > 0 { rowSeparator }
                    ActivityRow(spec: spec, isOn: selection == spec.level) {
                        selection = spec.level
                    }
                }
            }
            .padding(.vertical, 4)
        }
    }

    private var rowSeparator: some View {
        Rectangle()
            .fill(AppColor.Onb.separator)
            .frame(height: 1.0 / displayScale)
            .padding(.horizontal, 16)
    }
}

private struct ActivityRowSpec {

    let level: ActivityLevel
    let example: LocalizedStringKey
}

private struct ActivityRow: View {

    let spec: ActivityRowSpec
    let isOn: Bool
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 14) {
                radio

                VStack(alignment: .leading, spacing: 2) {
                    Text(spec.level.title)
                        .font(AppFont.rowTitle)
                        .tracking(-0.32)
                        .foregroundStyle(isOn ? AppColor.Onb.accent : AppColor.Onb.text)
                        .animation(AppMotion.ease(duration: AppMotion.Duration.segmentedThumb), value: isOn)

                    Text(spec.example)
                        .font(AppFont.footnote)
                        .tracking(-0.08)
                        .foregroundStyle(AppColor.Onb.textSec)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var radio: some View {
        ZStack {
            Circle()
                .strokeBorder(isOn ? AppColor.Onb.accent : AppColor.Onb.textTer, lineWidth: 1.5)
                .background(
                    Circle().fill(isOn ? AppColor.Onb.accent : Color.clear)
                )
                .frame(width: 22, height: 22)

            if isOn {
                Circle()
                    .fill(Color.white)
                    .frame(width: 8, height: 8)
            }
        }
        .animation(AppMotion.ease(duration: AppMotion.Duration.segmentedThumb), value: isOn)
    }
}
