import SwiftUI

struct RecipePhotoRow: View {

    private static let thumbSize: CGFloat = 44

    let photo: RecipeDraftViewModel.PhotoState
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 11) {
                RecipePhotoThumb(photo: photo, size: Self.thumbSize)
                VStack(alignment: .leading, spacing: 1) {
                    Text(title)
                        .font(AppFont.rowTitle)
                        .kerning(-0.24)
                        .foregroundStyle(AppColor.textPrimary)
                    Text(subtitle)
                        .font(AppFont.caption1)
                        .kerning(-0.05)
                        .foregroundStyle(photo.isFailed ? AppColor.destructive : AppColor.textSecondary)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                accessory
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 9)
            .contentShape(Rectangle())
        }
        .buttonStyle(RowHighlightPressStyle())
    }

    private var title: String {
        photo.hasPhoto ? String(localized: "Photo") : String(localized: "Add photo")
    }

    private var subtitle: String {
        switch photo {
        case .none: String(localized: "A shot of the finished dish")
        case .uploading: String(localized: "Uploading…")
        case .uploaded: String(localized: "Tap to replace or remove")
        case .failed: String(localized: "Didn't upload — tap for options")
        }
    }

    @ViewBuilder
    private var accessory: some View {
        if photo.isUploading {
            ProgressView()
                .progressViewStyle(.circular)
                .tint(AppColor.photoChipSpinner)
                .frame(width: 24, height: 24)
        } else {
            Image(systemName: "chevron.right")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(AppColor.textTertiary)
                .frame(width: 24, height: 24)
        }
    }
}
