import SwiftUI

extension Text {

    func eyebrowStyle() -> some View {
        font(AppFont.sectionLabel)
            .foregroundStyle(AppColor.textSecondary)
    }
}
