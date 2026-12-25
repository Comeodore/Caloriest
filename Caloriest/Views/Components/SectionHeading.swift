import SwiftUI

struct SectionHeading: View {

    private let text: Text

    init(_ key: LocalizedStringKey) {
        text = Text(key)
    }

    init(title: String) {
        text = Text(title)
    }

    var body: some View {
        text
            .eyebrowStyle()
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 4)
            .padding(.top, 16)
            .padding(.bottom, 8)
            .headingAboveBar()
    }
}
