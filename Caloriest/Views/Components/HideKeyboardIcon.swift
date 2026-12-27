import SwiftUI

struct HideKeyboardIcon: View {

    var body: some View {
        VStack(spacing: 2) {
            Image(systemName: "keyboard")
                .font(.system(size: 18, weight: .medium))
            Image(systemName: "chevron.compact.down")
                .font(.system(size: 14, weight: .semibold))
        }
        .foregroundStyle(AppColor.textSecondary)
        .accessibilityElement()
        .accessibilityLabel("Hide keyboard")
    }
}
