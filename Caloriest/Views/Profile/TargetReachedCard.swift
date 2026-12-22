import SwiftUI

struct TargetReachedCard: View {

    let uid: String
    let profile: PrivateProfile
    let weightKg: Double

    private var isReached: Bool {
        WeightProgress.make(
            visible: [],
            currentKg: weightKg,
            goal: profile.goal,
            targetKg: profile.targetKg
        ).target == .reached
    }

    private var keepingWeight: PlanEditorViewModel {
        let editor = PlanEditorViewModel(profile: profile, weightKg: weightKg)
        editor.draft.goal = .maintain
        editor.usesCalculatedTarget = true
        return editor
    }

    var body: some View {
        if isReached {
            CaloriesCardSurface(padding: 16) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("You reached your target weight")
                        .font(AppFont.headline)
                        .foregroundStyle(AppColor.textPrimary)
                    if let kcal = keepingWeight.draft.dailyKcal {
                        Text("Your daily target is still set to change your weight. To stay where you are, eat about \(KcalFormat.plain(kcal)) kcal a day.")
                            .font(AppFont.subhead)
                            .foregroundStyle(AppColor.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Button(action: keepWeight) {
                        Text("Keep my weight")
                            .font(AppFont.headline)
                            .foregroundStyle(AppColor.textLink)
                            .frame(minHeight: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .padding(.top, -4)
                    .padding(.bottom, -12)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .transition(.opacity)
        }
    }

    private func keepWeight() {
        _ = keepingWeight.save(uid: uid)
    }
}
