import SwiftUI

struct AddFoodSheetHeader: View {

    let title: String
    let doneEnabled: Bool
    let onCancel: () -> Void
    let onDone: () -> Void

    var body: some View {
        ZStack {
            HStack {
                Button(action: onCancel) {
                    Text("Cancel")
                        .font(.system(size: 17, weight: .regular, design: .default))
                        .foregroundStyle(AppColor.textLink)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 8)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Cancel")
                Spacer()
                Button {
                    guard doneEnabled else { return }
                    onDone()
                } label: {
                    Text("Done")
                        .font(.system(size: 17, weight: .semibold, design: .default))
                        .foregroundStyle(doneEnabled ? AppColor.textLink : AppColor.textTertiary)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 8)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(!doneEnabled)
                .accessibilityLabel("Done")
            }
            Text(title)
                .font(.system(size: 17, weight: .semibold, design: .default))
                .kerning(-0.43)
                .foregroundStyle(AppColor.textPrimary)
                .lineLimit(1)
                .truncationMode(.tail)
        }
        .frame(height: 44)
        .padding(.horizontal, 8)
    }
}
