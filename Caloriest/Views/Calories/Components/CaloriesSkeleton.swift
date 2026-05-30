import OSLog
import SwiftUI

struct CaloriesSkeleton: View {

    private static let logger = Logger(subsystem: "com.caloriest.app", category: "Diary")

    private static let mealTitles = ["Breakfast", "Lunch", "Dinner", "Snacks"]

    var body: some View {
        VStack(spacing: 0) {
            heroBlock
                .padding(.top, 4)
            ForEach(Self.mealTitles, id: \.self) { title in
                mealHeaderBlock(title: title)
            }
        }
        .redacted(reason: .placeholder)
        .accessibilityHidden(true)
        .onAppear {
            Self.logger.info("[Diary] CaloriesSkeleton.appear")
        }
    }

    private var heroBlock: some View {
        CaloriesCardSurface(padding: 20) {
            HStack(alignment: .center, spacing: 18) {
                Circle()
                    .stroke(AppColor.bgTint, lineWidth: 12)
                    .frame(width: 128, height: 128)
                VStack(alignment: .leading, spacing: 0) {
                    Text("REMAINING")
                        .font(.system(size: 13, weight: .medium, design: .default))
                        .foregroundStyle(AppColor.textSecondary)
                    Text("0000")
                        .font(AppFont.heroRemaining)
                        .foregroundStyle(AppColor.textPrimary)
                        .padding(.top, 4)
                    Text("0 eaten of 0000 goal")
                        .font(.system(size: 13, weight: .regular, design: .default).monospacedDigit())
                        .foregroundStyle(AppColor.textSecondary)
                        .padding(.top, 6)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .padding(.horizontal, 16)
    }

    private func mealHeaderBlock(title: String) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(title)
                .font(.system(size: 22, weight: .bold, design: .default))
                .foregroundStyle(AppColor.textPrimary)
                .padding(.horizontal, 4)
                .padding(.bottom, 8)
            CaloriesCardSurface(padding: 0) {
                HStack(alignment: .center, spacing: 0) {
                    Text("No food logged.")
                        .font(.system(size: 15, weight: .regular, design: .default).monospacedDigit())
                        .foregroundStyle(AppColor.textSecondary)
                    Spacer(minLength: 0)
                    Text("Add")
                        .font(.system(size: 15, weight: .medium, design: .default))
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
