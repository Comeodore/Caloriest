import SwiftUI

struct OnbForecastLines: View {

    static let cannotLoseSafelyText = String(
        localized: "Your safe minimum is not below what you burn, so you would not lose weight this way"
    )

    let draft: OnboardingDraftViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            if let paceText {
                Text(paceText)
                    .font(AppFont.rowTitle)
                    .foregroundStyle(AppColor.Onb.text)
            }
            if let arrivalText {
                Text(arrivalText)
                    .font(AppFont.footnote)
                    .foregroundStyle(AppColor.Onb.textSec)
            }
            if let energyText {
                Text(energyText)
                    .font(AppFont.footnote)
                    .foregroundStyle(AppColor.Onb.textSec)
            }
        }
        .monospacedDigit()
        .fixedSize(horizontal: false, vertical: true)
        .contentTransition(.opacity)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var leadsToTheGoal: Bool {
        guard let goal = draft.goal, let forecast = draft.forecast else { return false }
        return forecast.leads(towards: goal)
    }

    private var paceText: String? {
        guard let goal = draft.goal, goal != .maintain, let forecast = draft.forecast else { return nil }
        guard !draft.cannotLoseSafely else { return Self.cannotLoseSafelyText }
        return forecast.paceText(for: goal)
    }

    private var arrivalText: String? {
        guard leadsToTheGoal else { return nil }
        guard let targetKg = draft.targetKg, draft.targetProblem == nil else {
            return String(localized: "Enter a target weight to see the date")
        }
        return draft.forecast?.arrivalText(targetKg: targetKg, from: .today())
    }

    private var energyText: String? {
        guard let delta = draft.maintenanceDeltaKcal, delta != 0 else { return nil }
        let amount = KcalFormat.plain(abs(delta))
        return delta < 0
            ? String(localized: "\(amount) kcal a day less than you burn")
            : String(localized: "\(amount) kcal a day more than you burn")
    }
}
