import SwiftUI

struct TrendRangePicker: View {

    @Binding var range: TrendRange

    var body: some View {
        SegmentedControl(
            TrendRange.allCases.map { (value: $0, label: $0.title) },
            selection: Binding(
                get: { range },
                set: { newRange in
                    withAnimation(AppMotion.ease(duration: AppMotion.Duration.weightRangeSwitch)) {
                        range = newRange
                    }
                }
            )
        )
    }
}
