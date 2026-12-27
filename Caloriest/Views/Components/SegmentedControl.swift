import SwiftUI

struct SegmentedControl<Value: Hashable>: View {

    struct Segment: Identifiable {
        let value: Value
        let label: String

        var id: String {
            label
        }
    }

    let segments: [Segment]
    @Binding var selection: Value

    init(_ options: [(value: Value, label: String)], selection: Binding<Value>) {
        segments = options.map { Segment(value: $0.value, label: $0.label) }
        _selection = selection
    }

    var body: some View {
        Picker("", selection: $selection) {
            ForEach(segments) { segment in
                Text(segment.label).tag(segment.value)
            }
        }
        .pickerStyle(.segmented)
        .labelsHidden()
    }
}
