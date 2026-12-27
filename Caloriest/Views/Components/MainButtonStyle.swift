import SwiftUI

struct MainButtonStyle: ButtonStyle {

    enum Role {
        case main
        case secondary
        case inactive
    }

    enum Size {
        case wide
        case compact
    }

    static let height: CGFloat = 52
    static let compactHeight: CGFloat = 46

    var role: Role = .main
    var size: Size = .wide
    var fill: Color = AppColor.accentCta
    var label: Color = AppColor.textOnAccent

    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(AppFont.headline)
            .kerning(-0.43)
            .monospacedDigit()
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            .foregroundStyle(textColor)
            .padding(.horizontal, 20)
            .frame(maxWidth: size == .wide ? .infinity : nil)
            .frame(height: size == .wide ? Self.height : Self.compactHeight)
            .background { surface }
            .contentShape(Capsule())
            .opacity(isEnabled ? 1 : 0.5)
            .pressTransform(
                isPressed: configuration.isPressed && role != .inactive,
                restingOpacity: 1,
                pressedOpacity: 0.9,
                pressedScale: 0.97,
                duration: AppMotion.Duration.pressScale
            )
            .animation(AppMotion.ease(duration: AppMotion.Duration.recipeCtaColor), value: role)
    }

    private var textColor: Color {
        switch role {
        case .main: label
        case .secondary: AppColor.textPrimary
        case .inactive: AppColor.textSecondary
        }
    }

    @ViewBuilder
    private var surface: some View {
        switch role {
        case .main: Capsule().fill(fill)
        case .secondary: Capsule().fill(AppColor.bgTintStrong)
        case .inactive: Color.clear.floatingSurface(Capsule())
        }
    }
}

extension ButtonStyle where Self == MainButtonStyle {

    static var main: MainButtonStyle {
        MainButtonStyle()
    }

    static var secondary: MainButtonStyle {
        MainButtonStyle(role: .secondary)
    }

    static func main(isReady: Bool, fill: Color = AppColor.accentCta) -> MainButtonStyle {
        MainButtonStyle(role: isReady ? .main : .inactive, fill: fill)
    }

    static var mainCompact: MainButtonStyle {
        MainButtonStyle(size: .compact)
    }
}

struct MainButtonLabel: View {

    let title: String
    var systemImage: String?
    var isBusy: Bool = false

    var body: some View {
        HStack(spacing: 8) {
            if isBusy {
                ProgressView()
                    .tint(AppColor.textOnAccent)
            } else if let systemImage {
                Image(systemName: systemImage)
                    .contentTransition(.symbolEffect(.replace))
            }
            Text(title)
                .contentTransition(.opacity)
        }
    }
}
