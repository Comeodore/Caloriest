import SwiftUI

struct BodyStepView: View {

    @Bindable var draft: OnboardingDraftViewModel
    let onNext: () -> Void

    @State private var heightFocused: Bool = false
    @State private var weightFocused: Bool = false

    private var missing: LocalizedStringKey? {
        if draft.heightCm == nil { return "Enter your height" }
        return draft.currentKg == nil ? "Enter your weight" : nil
    }

    var body: some View {
        VStack(spacing: 0) {
            OnbContent {
                OnbHead(
                    title: "Height and current weight",
                    sub: "They show how much your body burns. Today's weight is also your first entry"
                )

                bodyBento
                    .padding(.top, 14)

                Spacer(minLength: 0)

                OnbWhy("You can correct your height later in your profile and log your weight any time")
            }

            OnbCta("Continue", missing: missing, onTap: handleContinue)
        }
        .onAppear {
            heightFocused = draft.heightCm == nil
        }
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
            label: String(localized: "Height"),
            value: $draft.heightCm,
            focused: $heightFocused,
            unit: String(localized: "cm"),
            minimum: HeightLimits.minCm,
            maximum: HeightLimits.maxCm,
            step: 0.1,
            precision: 1,
            hintAsSubtitle: true
        )
    }

    private var weightRow: some View {
        OnbNumericRow(
            label: String(localized: "Weight today"),
            value: $draft.currentKg,
            focused: $weightFocused,
            unit: String(localized: "kg"),
            minimum: WeightLimits.minKg,
            maximum: WeightLimits.maxKg,
            step: 0.1,
            precision: WeightLimits.precision,
            hintAsSubtitle: true
        )
    }

    private func handleContinue() {
        heightFocused = false
        weightFocused = false
        onNext()
    }
}
