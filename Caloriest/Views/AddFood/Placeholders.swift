import CaloriestShared
import OSLog
import SwiftUI

struct ScanPlaceholderView: View {

    private static let logger = Logger(subsystem: "com.caloriest.app", category: "AddFood")

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 0) {
            AddFoodSheetHeader(
                title: "Scan",
                leading: .back { dismiss() },
                doneEnabled: false,
                onDone: handleNoop
            )
            placeholderBody(message: "ScanView — wired in P19.")
        }
        .background(AppColor.bgBase)
        .toolbar(.hidden, for: .navigationBar)
        .onAppear {
            Self.logger.info("[AddFood] ScanPlaceholder.appear")
        }
    }

    private func handleNoop() {}
}

struct QuickAddPlaceholderView: View {

    private static let logger = Logger(subsystem: "com.caloriest.app", category: "AddFood")

    let meal: Meal

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 0) {
            AddFoodSheetHeader(
                title: "Quick Add",
                leading: .back { dismiss() },
                doneEnabled: false,
                onDone: handleNoop
            )
            placeholderBody(message: "QuickAddView for \(meal.displayName) — wired in P20.")
        }
        .background(AppColor.bgBase)
        .toolbar(.hidden, for: .navigationBar)
        .onAppear {
            Self.logger.info("[AddFood] QuickAddPlaceholder.appear meal=\(meal.rawValue, privacy: .public)")
        }
    }

    private func handleNoop() {}
}

struct PortionPickerPlaceholderView: View {

    private static let logger = Logger(subsystem: "com.caloriest.app", category: "AddFood")

    let selected: SelectedFood
    let meal: Meal

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 0) {
            AddFoodSheetHeader(
                title: "Portion",
                leading: .back { dismiss() },
                doneEnabled: false,
                onDone: handleNoop
            )
            VStack(spacing: 12) {
                Text(selected.name)
                    .font(AppFont.title2)
                    .foregroundStyle(AppColor.textPrimary)
                Text("→ \(meal.displayName)")
                    .font(AppFont.subhead)
                    .foregroundStyle(AppColor.textSecondary)
                Text("PortionPickerView — wired in P21.")
                    .font(AppFont.footnote)
                    .foregroundStyle(AppColor.textTertiary)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .background(AppColor.bgBase)
        .toolbar(.hidden, for: .navigationBar)
        .onAppear {
            Self.logger.info("[AddFood] PortionPickerPlaceholder.appear meal=\(meal.rawValue, privacy: .public)")
        }
    }

    private func handleNoop() {}
}

private func placeholderBody(message: String) -> some View {
    VStack(spacing: 8) {
        Text(message)
            .font(AppFont.footnote)
            .foregroundStyle(AppColor.textSecondary)
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
}
