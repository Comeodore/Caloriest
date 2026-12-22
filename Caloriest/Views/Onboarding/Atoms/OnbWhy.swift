import SwiftUI

struct OnbWhy: View {

    let text: LocalizedStringKey

    init(_ text: LocalizedStringKey) {
        self.text = text
    }

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Text("i")
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(AppColor.Onb.textTer)
                .frame(width: 14, height: 14)
                .overlay(
                    Circle()
                        .stroke(AppColor.Onb.textTer, lineWidth: 1)
                )
                .padding(.top, 2)

            Text(text)
                .font(AppFont.caption1)
                .tracking(-0.08)
                .lineSpacing(12 * 0.45)
                .foregroundStyle(AppColor.Onb.textSec)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 4)
        .padding(.top, 12)
        .padding(.bottom, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
