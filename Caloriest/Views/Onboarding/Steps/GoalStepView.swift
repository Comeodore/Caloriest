import CaloriestShared
import OSLog
import SwiftUI

struct GoalStepView: View {

    private static let logger = Logger(subsystem: "com.caloriest.app", category: "Onboarding")
    private static let rows: [GoalRowSpec] = [
        GoalRowSpec(
            goal: .lose,
            name: "Lose weight",
            example: "A small daily deficit. We'll show pace next",
            icon: .lose
        ),
        GoalRowSpec(
            goal: .maintain,
            name: "Maintain",
            example: "Eat to your baseline. Skip the pace step",
            icon: .maintain
        ),
        GoalRowSpec(
            goal: .gain,
            name: "Gain weight",
            example: "A small daily surplus. We'll show pace next",
            icon: .gain
        )
    ]

    let draft: OnboardingDraftViewModel
    let onNext: () -> Void

    private var canContinue: Bool {
        draft.goal != nil
    }

    var body: some View {
        VStack(spacing: 0) {
            OnbContent {
                OnbHead(
                    title: "What are you here for?",
                    sub: "Pick the direction —",
                    subBold: "we'll keep it gentle"
                )

                goalList
                    .padding(.top, 14)

                Spacer(minLength: 0)

                OnbWhy(
                    "Maintain skips the next step and goes straight to your target"
                )
            }

            OnbCta("Continue", disabled: !canContinue, onTap: handleContinue)
                .accessibilityIdentifier(AccessibilityID.Onboarding.Goal.continueButton)
        }
        .onAppear(perform: handleAppear)
        .onDisappear { Self.logger.info("[Onb] Onb.goal.disappear") }
    }

    private var goalList: some View {
        VStack(spacing: 10) {
            ForEach(Self.rows, id: \.goal) { spec in
                GoalCard(
                    spec: spec,
                    isOn: draft.goal == spec.goal
                ) {
                    select(spec.goal)
                }
                .accessibilityIdentifier(AccessibilityID.Onboarding.Goal.cardID(for: spec.goal))
            }
        }
    }

    private func select(_ goal: Goal) {
        guard draft.goal != goal else { return }
        draft.goal = goal
        Self.logger.info("[Onb] Onb.goal.select \(goal.rawValue, privacy: .public)")
    }

    private func handleAppear() {
        Self.logger.info(
            "[Onb] Onb.goal.appear value=\(draft.goal?.rawValue ?? "nil", privacy: .public)"
        )
    }

    private func handleContinue() {
        Self.logger.info(
            "[Onb] Onb.goal.continue tap value=\(draft.goal?.rawValue ?? "nil", privacy: .public)"
        )
        onNext()
    }
}

private struct GoalRowSpec {

    let goal: Goal
    let name: String
    let example: String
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
                        Text(spec.name)
                            .font(.system(size: 17, weight: .semibold))
                            .tracking(-0.43)
                            .foregroundStyle(isOn ? AppColor.Onb.accent : AppColor.Onb.text)
                            .animation(AppMotion.ease(duration: 0.22), value: isOn)

                        Text(spec.example)
                            .font(.system(size: 13, weight: .regular))
                            .tracking(-0.08)
                            .foregroundStyle(AppColor.Onb.textSec)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)

                    GoalChevronRightShape()
                        .stroke(
                            AppColor.Onb.textTer,
                            style: StrokeStyle(
                                lineWidth: 1.8 * (14.0 / 24.0),
                                lineCap: .round,
                                lineJoin: .round
                            )
                        )
                        .frame(width: 14, height: 14)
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
                    style: StrokeStyle(
                        lineWidth: 1.8 * (20.0 / 24.0),
                        lineCap: .round,
                        lineJoin: .round
                    )
                )
                .frame(width: 20, height: 20)
        }
        .frame(width: 40, height: 40)
        .animation(AppMotion.ease(duration: 0.22), value: isOn)
    }

    private var iconShape: AnyShape {
        switch spec.icon {
        case .lose: AnyShape(GoalArrowDownShape())
        case .maintain: AnyShape(GoalMinusShape())
        case .gain: AnyShape(GoalArrowUpShape())
        }
    }
}

private struct GoalArrowDownShape: Shape {

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let sx = rect.width / 24.0
        let sy = rect.height / 24.0
        path.move(to: CGPoint(x: 12 * sx, y: 5 * sy))
        path.addLine(to: CGPoint(x: 12 * sx, y: 19 * sy))
        path.move(to: CGPoint(x: 19 * sx, y: 12 * sy))
        path.addLine(to: CGPoint(x: 12 * sx, y: 19 * sy))
        path.addLine(to: CGPoint(x: 5 * sx, y: 12 * sy))
        return path
    }
}

private struct GoalArrowUpShape: Shape {

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let sx = rect.width / 24.0
        let sy = rect.height / 24.0
        path.move(to: CGPoint(x: 12 * sx, y: 19 * sy))
        path.addLine(to: CGPoint(x: 12 * sx, y: 5 * sy))
        path.move(to: CGPoint(x: 5 * sx, y: 12 * sy))
        path.addLine(to: CGPoint(x: 12 * sx, y: 5 * sy))
        path.addLine(to: CGPoint(x: 19 * sx, y: 12 * sy))
        return path
    }
}

private struct GoalMinusShape: Shape {

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let sx = rect.width / 24.0
        let sy = rect.height / 24.0
        path.move(to: CGPoint(x: 5 * sx, y: 12 * sy))
        path.addLine(to: CGPoint(x: 19 * sx, y: 12 * sy))
        return path
    }
}

private struct GoalChevronRightShape: Shape {

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let sx = rect.width / 24.0
        let sy = rect.height / 24.0
        path.move(to: CGPoint(x: 9 * sx, y: 18 * sy))
        path.addLine(to: CGPoint(x: 15 * sx, y: 12 * sy))
        path.addLine(to: CGPoint(x: 9 * sx, y: 6 * sy))
        return path
    }
}
