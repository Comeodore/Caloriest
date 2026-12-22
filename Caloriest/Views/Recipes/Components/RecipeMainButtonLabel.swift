import SwiftUI

struct RecipeMainButtonLabel: View {

    let title: String
    var systemImage: String?
    var isBusy: Bool = false

    var body: some View {
        HStack(spacing: 8) {
            if isBusy {
                ProgressView()
                    .tint(AppColor.textOnAccent)
            } else if let systemImage {
                Image(systemName: systemImage)
                    .contentTransition(.symbolEffect(.replace))
            }
            Text(title)
                .lineLimit(2)
                .contentTransition(.opacity)
        }
        .font(AppFont.headline)
        .foregroundStyle(AppColor.textOnAccent)
        .padding(.horizontal, 20)
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity, minHeight: 52)
        .background(AppColor.accentCta, in: Capsule())
        .contentShape(Capsule())
    }
}
