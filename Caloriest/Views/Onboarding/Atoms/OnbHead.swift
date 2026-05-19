import SwiftUI

struct OnbHead: View {

    let title: String

    let sub: String?

    let subBold: String?

    init(title: String, sub: String? = nil, subBold: String? = nil) {
        self.title = title
        self.sub = sub
        self.subBold = subBold
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(AppFont.title1)
                .tracking(-0.4)
                .lineSpacing(28 * 0.12)
                .foregroundStyle(AppColor.Onb.text)
                .fixedSize(horizontal: false, vertical: true)

            if sub != nil || subBold != nil {
                inlineSubLine
                    .font(AppFont.subhead)
                    .tracking(-0.24)
                    .lineSpacing(15 * 0.45)
                    .foregroundStyle(AppColor.Onb.textSec)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.top, 8)
        .padding(.bottom, 6)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var inlineSubLine: Text {
        let plain = sub ?? ""
        let bold = subBold ?? ""
        let joiner = (!plain.isEmpty && !bold.isEmpty) ? " " : ""
        let boldText = Text(bold)
            .fontWeight(.semibold)
            .foregroundStyle(AppColor.Onb.text)
        if plain.isEmpty {
            return boldText
        }
        if bold.isEmpty {
            return Text(plain)
        }
        return Text(plain) + Text(joiner) + boldText
    }
}
