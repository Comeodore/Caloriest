import SwiftUI

struct WriteFailureBanner: View {

    private let center: WriteFailureCenter = .shared

    var body: some View {
        ZStack {
            if let subject = center.current {
                plate(message: subject.refusalMessage)
                    .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .animation(AppMotion.standard(duration: AppMotion.Duration.toastIn), value: center.current)
    }

    private func plate(message: String) -> some View {
        HStack(alignment: .center, spacing: 10) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(AppFont.headline)
                .foregroundStyle(AppColor.accentWarn)
            Text(message)
                .font(AppFont.subhead)
                .foregroundStyle(AppColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            Button("OK") { center.dismiss() }
                .font(AppFont.bodyEmph)
                .foregroundStyle(AppColor.textLink)
                .buttonStyle(.plain)
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
        }
        .toastPlate()
    }
}
