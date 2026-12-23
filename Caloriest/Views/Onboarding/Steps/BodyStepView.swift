import SwiftUI

struct BodyStepView: View {

    @Bindable var draft: OnboardingDraftViewModel
    let onNext: () -> Void

    @State private var heightFocused: Bool = false
    @State private var weightFocused: Bool = false

    private var missing: String? {
        if draft.heightCm == nil { return String(localized: "Enter your height") }
        return draft.currentKg == nil ? String(localized: "Enter your weight") : nil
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

            OnbCta("Continue", missing: missing, onMissing: focusMissing, onTap: handleContinue)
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
            limit: .height,
            hintAsSubtitle: true
        )
    }

    private var weightRow: some View {
        OnbNumericRow(
            label: String(localized: "Weight today"),
            value: $draft.currentKg,
            focused: $weightFocused,
            unit: String(localized: "kg"),
            limit: .weight,
            hintAsSubtitle: true
        )
    }

    private func focusMissing() {
        if draft.heightCm == nil {
            heightFocused = true
        } else {
            weightFocused = true
        }
    }

    private func handleContinue() {
        heightFocused = false
        weightFocused = false
        onNext()
    }
}
