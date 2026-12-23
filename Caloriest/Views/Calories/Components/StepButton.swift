import SwiftUI

struct StepButton: View {

    let systemImage: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(AppColor.textPrimary)
                .frame(width: 32, height: 32)
                .background(Circle().fill(AppColor.bgTint))
                .contentShape(Circle().inset(by: -6))
        }
        .buttonStyle(.plain)
    }
}
