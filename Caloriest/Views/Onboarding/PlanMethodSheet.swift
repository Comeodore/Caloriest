import SwiftUI

struct PlanMethodSheet: View {

    let draft: OnboardingDraftViewModel

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    if let tdee = draft.tdee, let activity = draft.activity {
                        Text("Your body burns about \(KcalFormat.plain(tdee)) kcal a day.")
                            .font(AppFont.headline)
                        Text("We estimate this with the Mifflin–St Jeor formula from your sex, age, height and weight, and multiply it by your activity (×\(activity.multiplier.formatted())).")
                    }
                    if let paceSentence {
                        Text(paceSentence)
                    }
                    if let floorKcal = draft.floorKcal {
                        Text("The target never goes below \(KcalFormat.plain(floorKcal)) kcal, the safe minimum for you.")
                    }
                    Text("It is an estimate. Watch your weight for a few weeks and change the plan if it does not fit.")
                }
                .font(AppFont.subhead)
                .foregroundStyle(AppColor.textPrimary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(20)
            }
            .background(SheetBackground().ignoresSafeArea())
            .navigationTitle("How it is calculated")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }

    private var paceSentence: LocalizedStringKey? {
        let percent = draft.paceFraction.formatted(.percent.precision(.fractionLength(0)))
        switch draft.goal {
        case .lose: return "To lose weight you eat \(percent) less than that."
        case .gain: return "To gain weight you eat \(percent) more than that."
        case .maintain, nil: return nil
        }
    }
}
