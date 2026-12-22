import SwiftUI

struct GeminiEstimateLabel: View {

    var color: Color = AppColor.textSecondary

    var body: some View {
        HStack(spacing: 6) {
            GeminiSparkle(size: 13)
            Text("Estimate by Gemini")
                .font(AppFont.eyebrow)
                .kerning(0.3)
                .textCase(.uppercase)
                .foregroundStyle(color)
        }
    }
}
