import SwiftUI

struct AboutStepView: View {

    private static let earliestYear: Int = 1940
    private static let youngestAge: Int = 13

    @Bindable var draft: OnboardingDraftViewModel
    let onNext: () -> Void

    private var years: ClosedRange<Int> {
        Self.earliestYear...(CalendarDay.today().year - Self.youngestAge)
    }

    private var startYear: Int {
        CalendarDay.today().year - WheelStart.ageYears
    }

    private var missing: String? {
        draft.sex == nil ? String(localized: "Choose your sex") : nil
    }

    var body: some View {
        VStack(spacing: 0) {
            OnbContent {
                OnbHead(
                    title: "First, about you",
                    sub: "Your sex and age set how much energy your body uses"
                )
                ChoiceList(options: ChoiceOption<Sex>.all, selection: $draft.sex)
                    .padding(.top, 14)
                yearCard
                    .padding(.top, 12)
                Spacer(minLength: 0)
            }
            OnbCta("Continue", missing: missing, onTap: onNext)
        }
        .onAppear {
            draft.birthYear = draft.birthYear ?? startYear
        }
    }

    private var yearCard: some View {
        OnbBento {
            VStack(spacing: 0) {
                HStack {
                    Text("Year of birth")
                        .font(AppFont.headline)
                    Spacer()
                    if let age = draft.ageYears {
                        Text("Age \(age)")
                            .font(AppFont.subhead)
                            .monospacedDigit()
                            .foregroundStyle(AppColor.Onb.textSec)
                            .contentTransition(.numericText(value: Double(age)))
                            .animation(AppMotion.ease, value: age)
                    }
                }
                .padding(.horizontal, 18)
                .padding(.top, 16)
                YearWheel(
                    year: Binding(
                        get: { draft.birthYear ?? startYear },
                        set: { draft.birthYear = $0 }
                    ),
                    range: years
                )
                .frame(height: 150)
                .frame(maxWidth: .infinity)
            }
        }
    }
}
