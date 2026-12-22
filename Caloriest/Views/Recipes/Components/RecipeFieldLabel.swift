import SwiftUI

struct RecipeFieldLabel: View {

    let text: String

    init(_ text: String) {
        self.text = text
    }

    var body: some View {
        Text(text)
            .font(AppFont.eyebrow)
            .kerning(0.55)
            .textCase(.uppercase)
            .foregroundStyle(AppColor.textSecondary)
            .lineLimit(2)
            .padding(.horizontal, 4)
            .padding(.bottom, 7)
    }
}
