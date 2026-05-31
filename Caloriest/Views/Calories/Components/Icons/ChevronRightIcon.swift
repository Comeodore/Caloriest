import SwiftUI

struct ChevronRightIcon: View {

    let size: CGFloat
    let color: Color

    init(size: CGFloat = 15, color: Color) {
        self.size = size
        self.color = color
    }

    var body: some View {
        StrokeIcon(ChevronRightShape(), size: size, color: color)
    }
}
