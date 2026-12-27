import SwiftUI

struct OnbBento<Content: View>: View {

    @ViewBuilder var content: () -> Content

    var body: some View {
        GlassSurface(radius: Radius.card, padding: 0, style: .onb, content: content)
            .foregroundStyle(AppColor.Onb.text)
    }
}
