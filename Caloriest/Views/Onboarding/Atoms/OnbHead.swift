import SwiftUI

struct OnbHead: View {

    let title: LocalizedStringKey
    let sub: LocalizedStringKey

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(AppFont.title1)
                .tracking(-0.4)
                .lineSpacing(28 * 0.12)
                .foregroundStyle(AppColor.Onb.text)
                .fixedSize(horizontal: false, vertical: true)

            Text(sub)
                .font(AppFont.subhead)
                .tracking(-0.24)
                .lineSpacing(15 * 0.45)
                .foregroundStyle(AppColor.Onb.textSec)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.top, 8)
        .padding(.bottom, 6)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
