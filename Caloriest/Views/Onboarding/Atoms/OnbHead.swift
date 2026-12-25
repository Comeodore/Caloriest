import SwiftUI

struct OnbHead: View {

    let title: LocalizedStringKey
    let sub: LocalizedStringKey

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(title)
                .font(AppFont.largeTitle)
                .foregroundStyle(AppColor.Onb.text)
                .fixedSize(horizontal: false, vertical: true)
            Text(sub)
                .font(AppFont.body)
                .foregroundStyle(AppColor.Onb.textSec)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.top, 12)
        .padding(.bottom, 10)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
