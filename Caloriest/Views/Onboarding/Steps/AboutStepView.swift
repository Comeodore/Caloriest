import CaloriestShared
import OSLog
import SwiftUI

struct AboutStepView: View {

    private static let logger: Logger = .caloriest(.onboarding)

    let draft: OnboardingDraftViewModel
    let onNext: () -> Void
    let onYearTap: () -> Void

    private var selectedYear: Int? {
        guard let dob = draft.dateOfBirth else { return nil }
        return AppCalendar.shared.component(.year, from: dob)
    }

    private var age: Int? {
        guard let year = selectedYear else { return nil }
        return AppCalendar.shared.component(.year, from: Date()) - year
    }

    private var canContinue: Bool {
        draft.sex != nil && draft.dateOfBirth != nil
    }

    var body: some View {
        VStack(spacing: 0) {
            OnbContent {
                OnbHead(
                    title: "A little about you",
                    sub: "Two numbers that anchor",
                    subBold: "your baseline"
                )

                sexBento
                    .padding(.top, 14)

                yearBento
                    .padding(.top, 12)

                Spacer(minLength: 0)

                OnbWhy("Sex and age tune your resting metabolic rate. Tap the year card to change it")
            }

            OnbCta("Continue", disabled: !canContinue, onTap: handleContinue)
                .accessibilityIdentifier(AccessibilityID.Onboarding.About.continueButton)
        }
        .onAppear(perform: handleAppear)
        .onDisappear { Self.logger.info("[Onb] Onb.about.disappear") }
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
                            if let newValue {
                                Self.logger.info("[Onb] Onb.about.sex \(newValue.rawValue, privacy: .public)")
                            }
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
                            Text("Tap to pick")
                                .font(.system(size: 10.5, weight: .semibold))
                                .tracking(10.5 * 0.06)
                                .textCase(.uppercase)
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
                        .font(.system(size: 13, weight: .regular))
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
        .accessibilityIdentifier(AccessibilityID.Onboarding.About.yearWheel)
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

    private func sectionLabel(_ text: String) -> some View {
        Text(text)
            .font(AppFont.caption2)
            .tracking(11 * 0.06)
            .textCase(.uppercase)
            .foregroundStyle(AppColor.Onb.textSec)
            .padding(.horizontal, 16)
            .padding(.top, 14)
            .padding(.bottom, 8)
    }

    private func handleAppear() {
        Self.logger
            .info(
                "[Onb] Onb.about.appear hasSex=\(draft.sex != nil, privacy: .public) hasDob=\(draft.dateOfBirth != nil, privacy: .public)"
            )
    }

    private func handleYearTap() {
        onYearTap()
    }

    private func handleContinue() {
        Self.logger
            .info(
                "[Onb] Onb.about.continue tap sex=\(draft.sex?.rawValue ?? "nil", privacy: .public) year=\(selectedYear ?? -1, privacy: .public)"
            )
        onNext()
    }
}
