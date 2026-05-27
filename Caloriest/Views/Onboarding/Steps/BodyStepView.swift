import CaloriestShared
import OSLog
import SwiftUI

struct BodyStepView: View {

    private static let logger = Logger(subsystem: "com.caloriest.app", category: "Onboarding")
    private static let heightMinCm: Double = 120
    private static let heightMaxCm: Double = 220
    private static let weightMinKg: Double = 30
    private static let weightMaxKg: Double = 220

    let draft: OnboardingDraftViewModel
    let onNext: () -> Void

    @FocusState private var heightFocused: Bool
    @FocusState private var weightFocused: Bool

    private var canContinue: Bool {
        draft.heightCm != nil && draft.currentKg != nil
    }

    var body: some View {
        VStack(spacing: 0) {
            OnbContent {
                OnbHead(
                    title: "Height and current weight",
                    sub: "Both feed your baseline —",
                    subBold: "today's weight is your first log"
                )

                bodyBento
                    .padding(.top, 14)

                Spacer(minLength: 0)

                OnbWhy(
                    "Used to calculate your baseline. You can update either any time from your profile"
                )
            }

            OnbCta("Continue", disabled: !canContinue, onTap: handleContinue)
                .accessibilityIdentifier(AccessibilityID.Onboarding.Body.continueButton)
        }
        .onAppear(perform: handleAppear)
        .onDisappear { Self.logger.info("[Onb] Onb.body.disappear") }
    }

    private var bodyBento: some View {
        OnbBento {
            VStack(alignment: .leading, spacing: 0) {
                heightRow

                rowSeparator

                weightRow
            }
            .padding(.vertical, 4)
        }
    }

    private var rowSeparator: some View {
        Rectangle()
            .fill(AppColor.Onb.separator)
            .frame(height: 0.5)
            .padding(.horizontal, 18)
    }

    private var heightRow: some View {
        OnbNumericRow(
            label: "Height",
            value: heightCmBinding,
            focused: $heightFocused,
            unit: "cm",
            minimum: Self.heightMinCm,
            maximum: Self.heightMaxCm,
            step: 1,
            precision: 0,
            hintAsSubtitle: true
        )
        .accessibilityIdentifier(AccessibilityID.Onboarding.Body.heightField)
    }

    private var weightRow: some View {
        OnbNumericRow(
            label: "Weight today",
            value: currentKgBinding,
            focused: $weightFocused,
            unit: "kg",
            minimum: Self.weightMinKg,
            maximum: Self.weightMaxKg,
            step: 0.1,
            precision: 1,
            hintAsSubtitle: true
        )
        .accessibilityIdentifier(AccessibilityID.Onboarding.Body.weightField)
    }

    private var heightCmBinding: Binding<Double?> {
        Binding(
            get: { draft.heightCm },
            set: { newValue in
                draft.heightCm = newValue
                Self.logger.info(
                    "[Onb] Onb.body.height cm=\(newValue ?? -1, privacy: .public)"
                )
            }
        )
    }

    private var currentKgBinding: Binding<Double?> {
        Binding(
            get: { draft.currentKg },
            set: { newValue in
                draft.currentKg = newValue
                Self.logger.info(
                    "[Onb] Onb.body.weight kg=\(newValue ?? -1, privacy: .public)"
                )
            }
        )
    }

    private func handleAppear() {
        Self.logger
            .info(
                "[Onb] Onb.body.appear cm=\(draft.heightCm ?? -1, privacy: .public) kg=\(draft.currentKg ?? -1, privacy: .public)"
            )
    }

    private func handleContinue() {
        Self.logger
            .info(
                "[Onb] Onb.body.continue tap cm=\(draft.heightCm ?? -1, privacy: .public) kg=\(draft.currentKg ?? -1, privacy: .public)"
            )
        heightFocused = false
        weightFocused = false
        onNext()
    }
}
