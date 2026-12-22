import SwiftUI

struct OnbGoalList: View {

    private static let rows: [GoalRowSpec] = [
        GoalRowSpec(goal: .lose, example: "Eat a little less than you burn", icon: .lose),
        GoalRowSpec(goal: .maintain, example: "Eat as much as you burn", icon: .maintain),
        GoalRowSpec(goal: .gain, example: "Eat a little more than you burn", icon: .gain)
    ]

    @Binding var selection: Goal?

    var body: some View {
        VStack(spacing: 10) {
            ForEach(Self.rows, id: \.goal) { spec in
                GoalCard(spec: spec, isOn: selection == spec.goal) {
                    selection = spec.goal
                }
            }
        }
    }
}

private struct GoalRowSpec {

    let goal: Goal
    let example: LocalizedStringKey
    let icon: GoalIconKind
}

private enum GoalIconKind {
    case lose
    case maintain
    case gain
}

private struct GoalCard: View {

    let spec: GoalRowSpec
    let isOn: Bool
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            OnbBento {
                HStack(spacing: 14) {
                    iconTile

                    VStack(alignment: .leading, spacing: 2) {
                        Text(spec.goal.title)
                            .font(AppFont.headline)
                            .tracking(-0.43)
                            .foregroundStyle(isOn ? AppColor.Onb.accent : AppColor.Onb.text)
                            .animation(AppMotion.ease(duration: 0.22), value: isOn)

                        Text(spec.example)
                            .font(AppFont.footnote)
                            .tracking(-0.08)
                            .foregroundStyle(AppColor.Onb.textSec)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)

                    Image(systemName: isOn ? "checkmark.circle.fill" : "circle")
                        .font(.system(size: 20, weight: .medium))
                        .foregroundStyle(isOn ? AppColor.Onb.accent : AppColor.Onb.textTer)
                        .animation(AppMotion.ease(duration: 0.22), value: isOn)
                }
                .padding(.horizontal, 18)
                .padding(.vertical, 16)
            }
        }
        .buttonStyle(.plain)
    }

    private var iconTile: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(isOn ? AppColor.Onb.accent : AppColor.Onb.tint)

            iconShape
                .stroke(
                    isOn ? Color.white : AppColor.Onb.textSec,
                    style: .viewBox24Round(size: 20)
                )
                .frame(width: 20, height: 20)
        }
        .frame(width: 40, height: 40)
        .animation(AppMotion.ease(duration: 0.22), value: isOn)
    }

    private var iconShape: AnyShape {
        switch spec.icon {
        case .lose: AnyShape(GoalArrowDownShape())
        case .maintain: AnyShape(MinusShape())
        case .gain: AnyShape(GoalArrowUpShape())
        }
    }
}

private struct GoalArrowDownShape: Shape {

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let g = ViewBox24(rect)
        path.move(to: g.point(12, 5))
        path.addLine(to: g.point(12, 19))
        path.move(to: g.point(19, 12))
        path.addLine(to: g.point(12, 19))
        path.addLine(to: g.point(5, 12))
        return path
    }
}

private struct GoalArrowUpShape: Shape {

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let g = ViewBox24(rect)
        path.move(to: g.point(12, 19))
        path.addLine(to: g.point(12, 5))
        path.move(to: g.point(5, 12))
        path.addLine(to: g.point(12, 5))
        path.addLine(to: g.point(19, 12))
        return path
    }
}
