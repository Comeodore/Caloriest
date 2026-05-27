import CaloriestShared
import OSLog
import SwiftUI

struct TargetWeightStepView: View {

    private static let logger = Logger(subsystem: "com.caloriest.app", category: "Onboarding")
    private static let targetMinKg: Double = 30
    private static let targetMaxKg: Double = 220

    let draft: OnboardingDraftViewModel
    let onNext: () -> Void

    @FocusState private var targetFocused: Bool

    private var signedDeltaKg: Double? {
        guard let current = draft.currentKg, let target = draft.targetKg else { return nil }
        return target - current
    }

    private var directionMatchesGoal: Bool {
        guard let delta = signedDeltaKg, let goal = draft.goal else { return true }
        switch goal {
        case .gain: return delta > 0
        case .lose: return delta < 0
        case .maintain: return true
        }
    }

    private var deltaChipText: String? {
        guard let delta = signedDeltaKg, directionMatchesGoal else { return nil }
        let value = String(format: "%.1f", abs(delta))
        let sign = delta > 0 ? "+" : "−"
        return "\(sign)\(value) kg from today"
    }

    private var directionHint: String? {
        guard let current = draft.currentKg, let goal = draft.goal,
              signedDeltaKg != nil, !directionMatchesGoal else { return nil }
        let formattedCurrent = String(format: "%.1f", current)
        switch goal {
        case .gain: return "Target must be above \(formattedCurrent) kg to gain weight"
        case .lose: return "Target must be below \(formattedCurrent) kg to lose weight"
        case .maintain: return nil
        }
    }

    private var canContinue: Bool {
        draft.targetKg != nil && directionMatchesGoal
    }

    private var targetKgBinding: Binding<Double?> {
        Binding(
            get: { draft.targetKg },
            set: { newValue in
                let previous = draft.targetKg
                draft.targetKg = newValue
                if previous != newValue {
                    Self.logger.info(
                        "[Onb] Onb.targetWeight.value kg=\(newValue ?? -1, privacy: .public)"
                    )
                }
            }
        )
    }

    var body: some View {
        VStack(spacing: 0) {
            OnbContent {
                OnbHead(
                    title: "Where do you want to land?",
                    sub: "Set a target —",
                    subBold: "you can adjust it any time"
                )

                targetWeightBento
                    .padding(.top, 14)

                Spacer(minLength: 0)

                OnbWhy("We'll use this to track progress over time. Pace comes next.")
            }

            OnbCta("Continue", disabled: !canContinue, onTap: handleContinue)
                .accessibilityIdentifier(AccessibilityID.Onboarding.Pace.continueButton)
        }
        .onAppear(perform: handleAppear)
        .onDisappear { Self.logger.info("[Onb] Onb.targetWeight.disappear") }
    }

    private var targetWeightBento: some View {
        OnbBento {
            OnbNumericRow(
                label: "Target weight",
                value: targetKgBinding,
                focused: $targetFocused,
                unit: "kg",
                minimum: Self.targetMinKg,
                maximum: Self.targetMaxKg,
                step: 0.1,
                precision: 1,
                hint: directionHint,
                hintIsError: directionHint != nil
            ) {
                ZStack(alignment: .trailing) {
                    if let deltaChipText {
                        Text(deltaChipText)
                            .font(.system(size: 12.5, weight: .semibold))
                            .monospacedDigit()
                            .tracking(-0.08)
                            .foregroundStyle(AppColor.Onb.accent)
                            .lineLimit(1)
                            .fixedSize()
                            .transition(.opacity.combined(with: .offset(y: -4)))
                    }
                }
                .animation(AppMotion.ease(duration: AppMotion.Duration.onbFadeUp), value: deltaChipText)
            }
            .padding(.vertical, 4)
            .accessibilityIdentifier(AccessibilityID.Onboarding.Pace.targetWeightField)
        }
    }

    private func handleAppear() {
        Self.logger.info(
            "[Onb] Onb.targetWeight.appear goal=\(draft.goal?.rawValue ?? "nil", privacy: .public) current=\(draft.currentKg ?? -1, privacy: .public) target=\(draft.targetKg ?? -1, privacy: .public)"
        )
    }

    private func handleContinue() {
        Self.logger.info(
            "[Onb] Onb.targetWeight.continue tap target=\(draft.targetKg ?? -1, privacy: .public)"
        )
        targetFocused = false
        onNext()
    }
}
