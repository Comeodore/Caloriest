import SwiftUI

struct MinusIcon: View {

    let size: CGFloat
    let color: Color

    init(size: CGFloat = 18, color: Color) {
        self.size = size
        self.color = color
    }

    var body: some View {
        StrokeIcon(MinusShape(), size: size, color: color)
    }
}
