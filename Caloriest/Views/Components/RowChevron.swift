import SwiftUI

struct RowChevron: View {

    var body: some View {
        Image(systemName: "chevron.right")
            .font(AppFont.chipLabel.weight(.semibold))
            .foregroundStyle(AppColor.textTertiary)
    }
}
