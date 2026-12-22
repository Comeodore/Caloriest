import SwiftUI

struct FormHint: Equatable {

    let text: String
    let isProblem: Bool

    static func problem(_ text: String) -> FormHint {
        FormHint(text: text, isProblem: true)
    }

    static func note(_ text: String) -> FormHint {
        FormHint(text: text, isProblem: false)
    }
}

struct FormHintLine: View {

    let hint: FormHint?

    var body: some View {
        ZStack {
            if let hint {
                Text(hint.text)
                    .font(AppFont.footnote)
                    .foregroundStyle(hint.isProblem ? AppColor.destructive : AppColor.textSecondary)
                    .multilineTextAlignment(.center)
                    .lineLimit(3)
                    .padding(.horizontal, 24)
                    .padding(.top, 8)
                    .padding(.bottom, 4)
                    .id(hint.text)
                    .transition(.opacity)
            }
        }
        .frame(maxWidth: .infinity)
    }
}

extension View {

    func movesWithHint(_ hint: FormHint?) -> some View {
        animation(AppMotion.ease(duration: AppMotion.Duration.segmentedThumb), value: hint)
    }
}
