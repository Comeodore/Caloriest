import SwiftUI

struct KeyboardDismissButton: View {

    let visible: Bool
    let onTap: () -> Void

    var body: some View {
        HStack {
            Spacer(minLength: 0)
            if visible {
                Button(action: onTap) {
                    ZStack {
                        Circle()
                            .fill(.ultraThinMaterial)
                        Circle()
                            .strokeBorder(AppColor.borderGlass, lineWidth: 1)
                        Image(systemName: "xmark")
                            .font(.system(size: 18, weight: .medium))
                            .foregroundStyle(AppColor.textSecondary)
                    }
                    .frame(width: 48, height: 48)
                    .shadow(color: Color.black.opacity(0.12), radius: 12, x: 0, y: 5)
                    .contentShape(Circle())
                }
                .buttonStyle(.plain)
                .transition(.scale(scale: 0.6).combined(with: .opacity))
                .accessibilityLabel("Dismiss keyboard")
                .accessibilityIdentifier("addFoodSheet.keyboardDismiss")
            }
        }
        .padding(.trailing, 16)
        .padding(.bottom, 12)
        .animation(AppMotion.ease(duration: AppMotion.Duration.segmentedThumb), value: visible)
    }
}
