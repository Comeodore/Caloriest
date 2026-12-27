import SwiftUI

struct HairlineSeparator: View {

    var color: Color = AppColor.separator

    @Environment(\.pixelLength) private var pixelLength

    var body: some View {
        Rectangle()
            .fill(color)
            .frame(height: pixelLength)
    }
}

extension View {

    func hairlineBelow(_ shows: Bool) -> some View {
        overlay(alignment: .bottom) {
            if shows {
                HairlineSeparator()
            }
        }
    }
}
