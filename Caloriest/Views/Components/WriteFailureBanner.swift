import SwiftUI

struct WriteFailureBanner: View {

    private let center: WriteFailureCenter = .shared
    private let sync: SyncScheduler = .shared

    @State private var acknowledged: Standstill?

    private var standstill: Standstill? {
        sync.standstill == acknowledged ? nil : sync.standstill
    }

    var body: some View {
        VStack(spacing: 8) {
            if let standstill {
                plate(message: standstill.message) { acknowledged = standstill }
                    .transition(.move(edge: .top).combined(with: .opacity))
            }
            if let subject = center.current {
                plate(message: subject.refusalMessage) { center.dismiss() }
                    .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .animation(AppMotion.standard(duration: AppMotion.Duration.toastIn), value: center.current)
        .animation(AppMotion.standard(duration: AppMotion.Duration.toastIn), value: standstill)
        .onChange(of: sync.standstill) { _, latest in
            if latest == nil { acknowledged = nil }
        }
    }

    private func plate(message: String, onDismiss: @escaping () -> Void) -> some View {
        HStack(alignment: .center, spacing: 10) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(AppFont.headline)
                .foregroundStyle(AppColor.accentWarn)
            Text(message)
                .font(AppFont.subhead)
                .foregroundStyle(AppColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            Button("OK", action: onDismiss)
                .font(AppFont.bodyEmph)
                .foregroundStyle(AppColor.textLink)
                .buttonStyle(.plain)
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
        }
        .toastPlate()
    }
}
