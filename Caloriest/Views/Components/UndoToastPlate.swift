import SwiftUI

struct UndoToastPlate: View {

    private static let trashCircleSize: CGFloat = 30

    let message: String
    let onUndo: () -> Void

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            HStack(alignment: .center, spacing: 10) {
                trashCircle
                Text(message)
                    .font(AppFont.subhead)
                    .kerning(-0.24)
                    .foregroundStyle(AppColor.textPrimary)
                    .lineLimit(1)
                    .truncationMode(.tail)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            Button(action: onUndo) {
                Text("Undo")
                    .font(AppFont.bodyEmph)
                    .kerning(-0.24)
                    .foregroundStyle(AppColor.textLink)
                    .padding(.horizontal, 14)
                    .frame(minWidth: 60, minHeight: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.scalePress)
            .padding(.vertical, -4)
        }
        .toastPlate()
    }

    private var trashCircle: some View {
        Circle()
            .fill(AppColor.destructive.opacity(0.16))
            .frame(width: Self.trashCircleSize, height: Self.trashCircleSize)
            .overlay {
                Image(systemName: "trash")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(AppColor.destructive)
            }
    }
}
