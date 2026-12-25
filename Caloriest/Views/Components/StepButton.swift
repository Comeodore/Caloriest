import SwiftUI

struct StepButton: View {

    enum Kind {
        case amount
        case page

        var diameter: CGFloat {
            self == .amount ? 44 : 32
        }

        var glyph: CGFloat {
            self == .amount ? 18 : 15
        }
    }

    let systemImage: String
    var kind: Kind = .amount
    let action: () -> Void

    @State private var steps: Int = 0

    var body: some View {
        Button {
            steps &+= 1
            action()
        } label: {
            Image(systemName: systemImage)
                .font(.system(size: kind.glyph, weight: .medium))
                .foregroundStyle(AppColor.textPrimary)
                .frame(width: kind.diameter, height: kind.diameter)
                .background(AppColor.bgTint, in: Circle())
                .contentShape(Circle().inset(by: kind == .amount ? 0 : -6))
        }
        .buttonStyle(.scalePress)
        .buttonRepeatBehavior(kind == .amount ? .enabled : .disabled)
        .sensoryFeedback(trigger: steps) { _, _ in kind == .amount ? .selection : nil }
    }
}
