import OSLog
import SwiftUI

struct TargetWeightStepView: View {

    let draft: OnboardingDraftViewModel

    let onNext: () -> Void

    private static let logger = Logger(subsystem: "com.caloriest.app", category: "Onboarding")

    private static let targetMinKg: Double = 30

    private static let targetMaxKg: Double = 220

    private var directionSign: String {
        draft.goal == .gain ? "+" : "−"
    }

    private var deltaChipText: String? {
        guard let current = draft.currentKg, let target = draft.targetKg else { return nil }
        let value = String(format: "%.1f", abs(current - target))
        return "\(directionSign)\(value) kg from today"
    }

    private var canContinue: Bool {
        draft.targetKg != nil
    }

    private var targetKgBinding: Binding<Double?> {
        Binding(
            get: { draft.targetKg },
            set: { newValue in
                let previous = draft.targetKg
                draft.targetKg = newValue
                if previous != newValue {
                    Self.logger.info(
                        "Onb.targetWeight.value kg=\(newValue ?? -1, privacy: .public)"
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
        }
        .onAppear(perform: handleAppear)
        .onDisappear { Self.logger.info("Onb.targetWeight.disappear") }
    }

    private var targetWeightBento: some View {
        OnbBento {
            OnbNumericRow(
                label: "Target weight",
                value: targetKgBinding,
                unit: "kg",
                minimum: Self.targetMinKg,
                maximum: Self.targetMaxKg,
                step: 0.1,
                precision: 1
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
        }
    }

    private func handleAppear() {
        Self.logger.info(
            "Onb.targetWeight.appear goal=\(draft.goal?.rawValue ?? "nil", privacy: .public) current=\(draft.currentKg ?? -1, privacy: .public) target=\(draft.targetKg ?? -1, privacy: .public)"
        )
    }

    private func handleContinue() {
        Self.logger.info(
            "Onb.targetWeight.continue tap target=\(draft.targetKg ?? -1, privacy: .public)"
        )
        UIApplication.shared.sendAction(
            #selector(UIResponder.resignFirstResponder),
            to: nil,
            from: nil,
            for: nil
        )
        onNext()
    }
}
