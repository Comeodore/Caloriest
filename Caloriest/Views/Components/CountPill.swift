import SwiftUI

struct CountPill: View {

    let title: LocalizedStringKey
    let count: Int
    let systemImage: String
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 8) {
                Text(title)
                    .contentTransition(.numericText(value: Double(count)))
                    .animation(AppMotion.ease(duration: AppMotion.Duration.segmentedThumb), value: count)
                Image(systemName: systemImage)
                    .font(.system(size: 14, weight: .semibold))
            }
        }
        .buttonStyle(.mainCompact)
        .shadow(color: Color.black.opacity(0.16), radius: 10, x: 0, y: 4)
    }
}
