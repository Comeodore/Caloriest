import SwiftUI

struct OnlineSearchNotice: View {

    let title: LocalizedStringKey
    let message: Text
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
                message
                    .font(AppFont.footnote)
                    .foregroundStyle(AppColor.textSecondary)
                Button(action: onRetry) {
                    Text("Try again")
                        .font(AppFont.rowTitle)
                        .foregroundStyle(AppColor.accentSystem)
                        .frame(minHeight: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, 14)
        .padding(.top, 12)
        .padding(.bottom, 2)
        .background(
            RoundedRectangle(cornerRadius: Radius.listGroupCard, style: .continuous)
                .fill(AppColor.bgTint)
        )
    }
}
