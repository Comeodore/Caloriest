import SwiftUI

struct RecipeFieldCaption: View {

    static let topPadding: CGFloat = 8

    private let text: LocalizedStringKey

    init(_ text: LocalizedStringKey) {
        self.text = text
    }

    var body: some View {
        Text(text)
            .font(AppFont.footnote)
            .foregroundStyle(AppColor.textSecondary)
            .fixedSize(horizontal: false, vertical: true)
            .contentTransition(.opacity)
            .padding(.horizontal, 4)
            .padding(.top, Self.topPadding)
    }
}
