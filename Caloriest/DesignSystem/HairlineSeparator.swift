import SwiftUI

struct HairlineSeparator: View {

    var color: Color = AppColor.separator

    var body: some View {
        Rectangle()
            .fill(color)
            .frame(height: 0.5)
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
