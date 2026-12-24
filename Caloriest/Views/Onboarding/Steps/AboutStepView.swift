import SwiftUI

struct AboutStepView: View {

    let draft: OnboardingDraftViewModel
    let onNext: () -> Void
    let onYearTap: () -> Void


    private var selectedYear: Int? {
        guard let dob = draft.dateOfBirth else { return nil }
        return AppCalendar.shared.component(.year, from: dob)
    }

    private var age: Int? {
        draft.ageYears
    }

    private var missing: String? {
        switch (draft.sex, draft.dateOfBirth) {
        case (nil, nil): String(localized: "Choose your sex and birth year")
        case (nil, _): String(localized: "Choose your sex")
        case (_, nil): String(localized: "Choose your birth year")
        default: nil
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            OnbContent {
                OnbHead(
                    title: "A little about you",
                    sub: "How much your body burns depends on sex and age"
                )

                sexBento
                    .padding(.top, 14)

                yearBento
                    .padding(.top, 12)

                Spacer(minLength: 0)

                OnbWhy("You can change both later in your profile")
            }

            OnbCta("Continue", missing: missing, onTap: handleContinue)
        }
    }

    private var sexBento: some View {
        OnbBento {
            VStack(alignment: .leading, spacing: 0) {
                sectionLabel("Sex")
                OnbSexSeg(
                    value: Binding(
                        get: { draft.sex },
                        set: { newValue in
                            draft.sex = newValue
                        }
                    )
                )
            }
            .padding(.vertical, 4)
            .padding(.bottom, 2)
        }
    }

    private var yearBento: some View {
        Button(action: handleYearTap) {
            OnbBento {
                VStack(alignment: .leading, spacing: 0) {
                    HStack(spacing: 4) {
                        Text("Year you were born")
                            .font(AppFont.caption2)
                            .tracking(11 * 0.06)
                            .textCase(.uppercase)
                            .foregroundStyle(AppColor.Onb.textSec)

                        Spacer()

                        HStack(spacing: 4) {
                            if selectedYear == nil {
                                Text("Tap to pick")
                                    .font(AppFont.eyebrow)
                                    .tracking(10.5 * 0.06)
                                    .textCase(.uppercase)
                            }
                            Image(systemName: "chevron.down")
                                .font(.system(size: 11, weight: .medium))
                                .foregroundStyle(AppColor.Onb.accent)
                        }
                        .foregroundStyle(AppColor.Onb.accent)
                    }
                    .padding(.horizontal, 16)
                    .padding(.top, 14)
                    .padding(.bottom, 8)

                    HStack(alignment: .firstTextBaseline) {
                        yearTextView

                        Spacer()

                        HStack(spacing: 4) {
                            Text("age")
                                .foregroundStyle(AppColor.Onb.textSec)
                            ageTextView
                        }
                        .font(AppFont.footnote)
                        .monospacedDigit()
                        .tracking(-0.08)
                    }
                    .padding(.horizontal, 18)
                    .padding(.top, 6)
                    .padding(.bottom, 18)
                }
                .padding(.bottom, 4)
            }
        }
        .buttonStyle(.plain)
    }

    private var yearTextView: some View {
        Group {
            if let year = selectedYear {
                Text(String(year))
                    .transition(
                        .opacity.combined(with: .offset(y: 8))
                    )
            } else {
                Text("—")
                    .transition(.opacity)
            }
        }
        .font(.system(size: 48, weight: .bold, design: .rounded))
        .monospacedDigit()
        .tracking(-1)
        .foregroundStyle(AppColor.Onb.text)
        .animation(AppMotion.ease(duration: AppMotion.Duration.onbFadeUp), value: selectedYear)
    }

    private var ageTextView: some View {
        Group {
            if let age {
                Text(String(age))
                    .transition(
                        .opacity.combined(with: .offset(y: 4))
                    )
            } else {
                Text("—")
                    .transition(.opacity)
            }
        }
        .fontWeight(.semibold)
        .foregroundStyle(AppColor.Onb.text)
        .animation(AppMotion.ease(duration: AppMotion.Duration.onbFadeUp), value: age)
    }

    private func sectionLabel(_ text: LocalizedStringKey) -> some View {
        Text(text)
            .font(AppFont.caption2)
            .tracking(11 * 0.06)
            .textCase(.uppercase)
            .foregroundStyle(AppColor.Onb.textSec)
            .padding(.horizontal, 16)
            .padding(.top, 14)
            .padding(.bottom, 8)
    }

    private func handleYearTap() {
        onYearTap()
    }

    private func handleContinue() {
        onNext()
    }
}
