import SwiftUI

extension View {

    func planMethodSheet(draft: OnboardingDraftViewModel, isPresented: Binding<Bool>) -> some View {
        modifier(PlanMethodPresenter(draft: draft, isPresented: isPresented))
    }
}

private struct PlanMethodPresenter: ViewModifier {

    private static let sideMargin: CGFloat = 28

    let draft: OnboardingDraftViewModel
    @Binding var isPresented: Bool

    @State private var textSize: CGSize = .zero

    func body(content: Content) -> some View {
        let sheet = PlanMethodSheet(draft: draft, textSize: textSize)
        content
            .background(alignment: .top) {
                PlanMethodText(draft: draft)
                    .fixedSize(horizontal: false, vertical: true)
                    .onGeometryChange(for: CGSize.self) { $0.size } action: { textSize = $0 }
                    .padding(.horizontal, Self.sideMargin)
                    .hidden()
            }
            .sheet(isPresented: $isPresented) { sheet }
    }
}

private struct PlanMethodSheet: View {

    let draft: OnboardingDraftViewModel
    let textSize: CGSize

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 0) {
            SheetHeader(
                title: String(localized: "How it is calculated"),
                ctaTitle: String(localized: "Done"),
                onCta: { dismiss() }
            )
            PlanMethodText(draft: draft)
                .frame(width: textSize.width)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity)
        .background(SheetBackground().ignoresSafeArea())
        .presentationDetents([.height(height)])
    }

    private var height: CGFloat {
        (SheetHeader.topPadding + SheetHeader.barHeight + textSize.height).rounded(.up)
    }
}

private struct PlanMethodText: View {

    let draft: OnboardingDraftViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            if let maintenanceKcal = draft.maintenanceKcal, let activity = draft.activity {
                Text("Your body burns about \(Quantity.kcal(maintenanceKcal)) a day.")
                    .font(AppFont.headline)
                Text("We estimate this with the Mifflin–St Jeor formula from your sex, age, height and weight, and multiply it by your activity (×\(activity.multiplier.formatted())).")
            }
            if let paceSentence {
                Text(paceSentence)
            }
            if let floorKcal = draft.floorKcal {
                Text("The target never goes below \(Quantity.kcal(floorKcal)), the safe minimum for you.")
            }
            Text("The target is an estimate. If it does not fit after a few weeks, change the plan.")
            Text("It does not follow your weight by itself. It is recalculated for your latest weigh-in when you change your goal, pace, activity or body data, or tap “Recalculate” in Profile.")
        }
        .font(AppFont.subhead)
        .foregroundStyle(AppColor.textPrimary)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, 20)
        .padding(.bottom, 12)
    }

    private var paceSentence: LocalizedStringKey? {
        let share = draft.shareOverMaintenance
        guard share != 0 else { return nil }
        let percent = abs(share).formatted(.percent.precision(.fractionLength(0)))
        if draft.floorEngaged {
            return share < 0 ? "You eat \(percent) less than that." : "You eat \(percent) more than that."
        }
        return share < 0
            ? "To lose weight you eat \(percent) less than that."
            : "To gain weight you eat \(percent) more than that."
    }
}
