import SwiftUI

struct UndoToastPlate: View {

    private static let plateRadius: CGFloat = 18
    private static let outerHorizontalPadding: CGFloat = 12
    private static let trashCircleSize: CGFloat = 30

    let message: String
    let undoIdentifier: String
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
                    .padding(.vertical, 8)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Undo delete")
            .accessibilityIdentifier(undoIdentifier)
        }
        .padding(.leading, 12)
        .padding(.trailing, 8)
        .padding(.vertical, 10)
        .background(plateBackground)
        .padding(.horizontal, Self.outerHorizontalPadding)
        .shadow(color: Color.black.opacity(0.16), radius: 16, x: 0, y: 12)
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

    @ViewBuilder
    private var plateBackground: some View {
        let shape = RoundedRectangle(cornerRadius: Self.plateRadius, style: .continuous)
        if #available(iOS 26.0, *) {
            shape
                .fill(.clear)
                .glassEffect(.regular.interactive(), in: shape)
        } else {
            shape
                .fill(.ultraThinMaterial)
                .overlay(shape.fill(AppColor.bgElevated))
                .directionalBevel(
                    highlight: AppColor.borderGlass,
                    shadow: AppColor.borderGlassDark
                )
                .clipShape(shape)
        }
    }
}
