import SwiftUI

struct RecipePhotoThumb: View {

    let photo: RecipeDraftViewModel.PhotoState
    var size: CGFloat = 44

    var body: some View {
        if let image = photo.stagedImage {
            stagedThumb(image)
        } else if let url = photo.uploadedURL {
            FoodEmojiChip.recipe(imageURL: url, emoji: nil, size: size)
        } else {
            emptyThumb
        }
    }

    private func stagedThumb(_ image: UIImage) -> some View {
        Color.clear
            .frame(width: size, height: size)
            .overlay(
                Image(uiImage: image)
                    .resizable()
                    .aspectRatio(contentMode: .fill)
            )
            .clipShape(RoundedRectangle(cornerRadius: Radius.recipeEmojiChip, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: Radius.recipeEmojiChip, style: .continuous)
                    .strokeBorder(AppColor.separator, lineWidth: 0.5)
            )
    }

    private var emptyThumb: some View {
        RoundedRectangle(cornerRadius: Radius.recipeEmojiChip, style: .continuous)
            .fill(AppColor.accentWarn.opacity(0.16))
            .frame(width: size, height: size)
            .overlay(
                Image(systemName: "camera.fill")
                    .font(.system(size: (size * 0.43).rounded(), weight: .medium))
                    .foregroundStyle(AppColor.accentWarn)
            )
    }
}
