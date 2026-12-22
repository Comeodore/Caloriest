import SwiftUI

struct AccountStatusView: View {

    let title: LocalizedStringKey
    let message: LocalizedStringKey
    let isBusy: Bool
    let onRetry: () -> Void
    let onSignOut: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            VStack(spacing: 12) {
                Text(title)
                    .font(AppFont.title2)
                    .foregroundStyle(AppColor.Onb.text)
                Text(message)
                    .font(AppFont.callout)
                    .foregroundStyle(AppColor.Onb.textSec)
                ProgressView()
                    .opacity(isBusy ? 1 : 0)
                    .padding(.top, 8)
            }
            .multilineTextAlignment(.center)
            .padding(.horizontal, 32)
            .frame(maxHeight: .infinity)

            OnbCta("Try again", isBusy: isBusy, onTap: onRetry)
                .padding(.bottom, -12)
            Button("Sign out", action: onSignOut)
                .font(AppFont.headline)
                .foregroundStyle(AppColor.Onb.textSec)
                .frame(height: 52)
                .disabled(isBusy)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(OnbBackground().ignoresSafeArea())
    }
}
