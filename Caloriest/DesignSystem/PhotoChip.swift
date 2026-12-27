import SwiftUI

struct PhotoChip: View {

    static let rowSize: CGFloat = 48

    let imageURL: String?
    var size: CGFloat = Self.rowSize
    var radius: CGFloat = Radius.photoChip

    var url: URL? {
        imageURL?.trimmedNonEmpty.flatMap(URL.init(string:))
    }

    var body: some View {
        if let url {
            FoodImageView(url: url, inset: (size * 0.04).rounded(), radius: radius) {
                AppColor.bgTint
            }
            .frame(width: size, height: size)
            .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .strokeBorder(AppColor.separator, lineWidth: 0.5)
            )
        }
    }
}

extension View {

    func photoRowHeight(_ photoSize: CGFloat = PhotoChip.rowSize) -> some View {
        frame(minHeight: photoSize)
            .fixedSize(horizontal: false, vertical: true)
    }
}
