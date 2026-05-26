import OSLog
import SwiftUI

struct ScanPlaceholderView: View {

    private static let logger = Logger(subsystem: "com.caloriest.app", category: "AddFood")

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 12) {
            Text("Scan")
                .font(AppFont.title2)
                .foregroundStyle(AppColor.textPrimary)
            Text("ScanView — wired in P19.")
                .font(AppFont.footnote)
                .foregroundStyle(AppColor.textSecondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(AppColor.bgBase)
        .onAppear {
            Self.logger.info("[AddFood] ScanPlaceholder.appear")
        }
    }
}

struct QuickAddPlaceholderView: View {

    private static let logger = Logger(subsystem: "com.caloriest.app", category: "AddFood")

    let meal: Meal

    var body: some View {
        VStack(spacing: 12) {
            Text("Quick Add")
                .font(AppFont.title2)
                .foregroundStyle(AppColor.textPrimary)
            Text("QuickAddView for \(meal.displayName) — wired in P20.")
                .font(AppFont.footnote)
                .foregroundStyle(AppColor.textSecondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(AppColor.bgBase)
        .onAppear {
            Self.logger.info("[AddFood] QuickAddPlaceholder.appear meal=\(meal.rawValue, privacy: .public)")
        }
    }
}

struct PortionPickerPlaceholderView: View {

    private static let logger = Logger(subsystem: "com.caloriest.app", category: "AddFood")

    let selected: SelectedFood
    let meal: Meal

    var body: some View {
        VStack(spacing: 12) {
            Text("Portion Picker")
                .font(AppFont.title2)
                .foregroundStyle(AppColor.textPrimary)
            Text("\(selected.name) → \(meal.displayName)")
                .font(AppFont.subhead)
                .foregroundStyle(AppColor.textSecondary)
            Text("PortionPickerView — wired in P21.")
                .font(AppFont.footnote)
                .foregroundStyle(AppColor.textTertiary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(AppColor.bgBase)
        .onAppear {
            Self.logger.info("[AddFood] PortionPickerPlaceholder.appear meal=\(meal.rawValue, privacy: .public)")
        }
    }
}
