import SwiftUI

extension Text {

    func eyebrowStyle() -> some View {
        font(AppFont.eyebrow)
            .kerning(0.55)
            .textCase(.uppercase)
            .foregroundStyle(AppColor.textSecondary)
    }
}
