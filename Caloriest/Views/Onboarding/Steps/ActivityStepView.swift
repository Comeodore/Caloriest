import CaloriestShared
import OSLog
import SwiftUI

struct ActivityStepView: View {

    private static let logger = Logger(subsystem: "com.caloriest.app", category: "Onboarding")
    private static let rows: [ActivityRowSpec] = [
        ActivityRowSpec(level: .sedentary, name: "Sedentary", example: "Office job, mostly sitting"),
        ActivityRowSpec(level: .light, name: "Light", example: "Standing or walking part of the day"),
        ActivityRowSpec(level: .moderate, name: "Moderate", example: "Walks daily, 2–3 workouts a week"),
        ActivityRowSpec(level: .active, name: "Active", example: "Manual work or 4–5 workouts a week"),
        ActivityRowSpec(level: .veryActive, name: "Very active", example: "Heavy training or athletic job")
    ]

    let draft: OnboardingDraftViewModel
    let onNext: () -> Void

    @Environment(\.displayScale) private var displayScale

    private var canContinue: Bool {
        draft.activity != nil
    }

    var body: some View {
        VStack(spacing: 0) {
            OnbContent {
                OnbHead(
                    title: "How active are you?",
                    sub: "Most days, on average"
                )

                activityBento
                    .padding(.top, 14)

                Spacer(minLength: 0)

                OnbWhy(
                    "Multipliers come from the standard TDEE table. Workouts you log later are extra on top"
                )
            }

            OnbCta("Continue", disabled: !canContinue, onTap: handleContinue)
                .accessibilityIdentifier(AccessibilityID.Onboarding.Activity.continueButton)
        }
        .onAppear(perform: handleAppear)
        .onDisappear { Self.logger.info("[Onb] Onb.activity.disappear") }
    }

    private var activityBento: some View {
        OnbBento {
            VStack(alignment: .leading, spacing: 0) {
                ForEach(Array(Self.rows.enumerated()), id: \.element.level) { index, spec in
                    if index > 0 { rowSeparator }
                    ActivityRow(
                        spec: spec,
                        isOn: draft.activity == spec.level
                    ) {
                        select(spec.level)
                    }
                    .accessibilityIdentifier(AccessibilityID.Onboarding.Activity.rowID(for: spec.level))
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

    private func select(_ level: ActivityLevel) {
        guard draft.activity != level else { return }
        draft.activity = level
        Self.logger.info("[Onb] Onb.activity.select \(level.rawValue, privacy: .public)")
    }

    private func handleAppear() {
        Self.logger.info(
            "[Onb] Onb.activity.appear value=\(draft.activity?.rawValue ?? "nil", privacy: .public)"
        )
    }

    private func handleContinue() {
        Self.logger.info(
            "[Onb] Onb.activity.continue tap value=\(draft.activity?.rawValue ?? "nil", privacy: .public)"
        )
        onNext()
    }
}

private struct ActivityRowSpec {

    let level: ActivityLevel
    let name: String
    let example: String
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
                    Text(spec.name)
                        .font(.system(size: 15.5, weight: .semibold))
                        .tracking(-0.32)
                        .lineSpacing(15.5 * 0.2)
                        .foregroundStyle(isOn ? AppColor.Onb.accent : AppColor.Onb.text)
                        .animation(AppMotion.ease(duration: 0.22), value: isOn)

                    Text(spec.example)
                        .font(.system(size: 12.5, weight: .regular))
                        .tracking(-0.08)
                        .lineSpacing(12.5 * 0.35)
                        .foregroundStyle(AppColor.Onb.textSec)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                Text(multiplierLabel)
                    .font(.system(size: 12.5, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .tracking(-0.08)
                    .foregroundStyle(isOn ? AppColor.Onb.accent : AppColor.Onb.textTer)
                    .animation(AppMotion.ease(duration: 0.22), value: isOn)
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
        .animation(AppMotion.ease(duration: 0.20), value: isOn)
    }

    private var multiplierLabel: String {
        String(format: "×%g", spec.level.multiplier)
    }
}
