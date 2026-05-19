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
                Text(inlineSubLine)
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

    private var inlineSubLine: AttributedString {
        let plain = sub ?? ""
        let bold = subBold ?? ""
        var result = AttributedString()
        if !plain.isEmpty {
            result.append(AttributedString(plain))
            if !bold.isEmpty {
                result.append(AttributedString(" "))
            }
        }
        if !bold.isEmpty {
            var span = AttributedString(bold)
            span.foregroundColor = AppColor.Onb.text
            span.inlinePresentationIntent = .stronglyEmphasized
            result.append(span)
        }
        return result
    }
}
