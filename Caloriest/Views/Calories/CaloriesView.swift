import OSLog
import SwiftUI

struct CaloriesView: View {

    private static let logger = Logger(subsystem: "com.caloriest.app", category: "Diary")

    let uid: String

    var body: some View {
        VStack(spacing: 8) {
            Text("Calories")
                .font(AppFont.title2)
                .foregroundStyle(AppColor.textPrimary)
            Text("Coming in P15 – P16")
                .font(AppFont.footnote)
                .foregroundStyle(AppColor.textSecondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .onAppear {
            Self.logger.info("[Diary] CaloriesView.appear uid=\(uid, privacy: .private)")
        }
        .onDisappear {
            Self.logger.info("[Diary] CaloriesView.disappear")
        }
    }
}
