import SwiftUI

struct CaloriesSkeleton: View {

    var body: some View {
        VStack(spacing: 0) {
            heroBlock
                .padding(.top, 4)
            ForEach(Meal.allCases) { meal in
                mealHeaderBlock(title: meal.displayName)
            }
        }
        .redacted(reason: .placeholder)
    }

    private var heroBlock: some View {
        CaloriesCardSurface(padding: 20) {
            HStack(alignment: .center, spacing: 18) {
                Circle()
                    .stroke(AppColor.bgTint, lineWidth: 12)
                    .frame(width: 128, height: 128)
                VStack(alignment: .leading, spacing: 0) {
                    Text("Remaining")
                        .font(AppFont.chipLabel)
                        .foregroundStyle(AppColor.textSecondary)
                        .frame(height: HeroCard.headlineHeight)
                    KcalValueLabel(
                        value: "0 000",
                        spacing: 6,
                        valueFont: AppFont.heroRemaining,
                        unitFont: .system(size: 16, weight: .medium)
                    )
                    .padding(.top, 2)
                    Text(verbatim: "Eaten 000 of 0 000")
                        .font(AppFont.footnote)
                        .foregroundStyle(AppColor.textSecondary)
                        .padding(.top, 4)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .padding(.horizontal, 16)
    }

    private func mealHeaderBlock(title: String) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(title)
                .font(AppFont.title2)
                .foregroundStyle(AppColor.textPrimary)
                .padding(.horizontal, 4)
                .padding(.bottom, 8)
            CaloriesCardSurface(padding: 0) {
                HStack(alignment: .center, spacing: 0) {
                    Text("No food logged.")
                        .font(.system(size: 15).monospacedDigit())
                        .foregroundStyle(AppColor.textSecondary)
                    Spacer(minLength: 0)
                    Text("Add")
                        .font(.system(size: 15, weight: .medium))
                        .foregroundStyle(AppColor.textLink)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 13)
            }
        }
        .padding(.top, 20)
        .padding(.horizontal, 16)
    }
}
