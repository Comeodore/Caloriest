import SwiftUI

struct OnlineSearchNotice: View {

    let title: LocalizedStringKey
    let message: String
    let onRetry: () -> Void

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 16))
                .foregroundStyle(AppColor.accentWarn)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(AppFont.rowTitle)
                    .foregroundStyle(AppColor.textPrimary)
                Text(message.sentencePerLine)
                    .font(AppFont.footnote)
                    .foregroundStyle(AppColor.textSecondary)
                Button(action: onRetry) {
                    Text("Try again")
                        .font(AppFont.rowTitle)
                        .foregroundStyle(AppColor.accentSystem)
                        .contentShape(Rectangle().inset(by: -12))
                }
                .buttonStyle(.plain)
                .padding(.top, 6)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background(
            RoundedRectangle(cornerRadius: Radius.listGroupCard, style: .continuous)
                .fill(AppColor.bgTint)
        )
    }
}
