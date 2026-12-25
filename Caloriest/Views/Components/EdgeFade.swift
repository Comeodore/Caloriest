import SwiftUI

struct EdgeFade: View {

    enum Bottom: Equatable {
        case open
        case aboveScreenEdge(CGFloat)
        case behindButton(gap: CGFloat)
    }

    static let underHeader: CGFloat = 12

    fileprivate static let dissolve = Gradient(stops: [
        .init(color: .black, location: 0),
        .init(color: .black.opacity(0.56), location: 0.25),
        .init(color: .black.opacity(0.25), location: 0.5),
        .init(color: .black.opacity(0.06), location: 0.75),
        .init(color: .clear, location: 1)
    ])
    private static let behindButton: CGFloat = 26

    var covered: CGFloat = 0
    var top: CGFloat = 0
    var bottom: Bottom = .open

    var body: some View {
        VStack(spacing: 0) {
            Color.clear
                .frame(height: covered)
            LinearGradient(gradient: Self.dissolve, startPoint: .bottom, endPoint: .top)
                .frame(height: top)
            Rectangle()
            LinearGradient(gradient: Self.dissolve, startPoint: .top, endPoint: .bottom)
                .frame(height: bottomLength)
        }
        .padding(.bottom, -bottomOverhang)
        .ignoresSafeArea(coveredRegions, edges: .bottom)
        .animation(AppMotion.ease(duration: AppMotion.Duration.segmentedThumb), value: bottom)
        .animation(AppMotion.ease(duration: AppMotion.Duration.segmentedThumb), value: covered)
    }

    private var bottomLength: CGFloat {
        switch bottom {
        case .open: 0
        case let .aboveScreenEdge(length): length
        case .behindButton: Self.behindButton
        }
    }

    private var bottomOverhang: CGFloat {
        guard case let .behindButton(gap) = bottom else { return 0 }
        return gap + Self.behindButton
    }

    private var coveredRegions: SafeAreaRegions {
        switch bottom {
        case .open: .all
        case .aboveScreenEdge: .container
        case .behindButton: []
        }
    }
}

private struct SideFade: View {

    let margin: CGFloat

    var body: some View {
        HStack(spacing: 0) {
            LinearGradient(gradient: EdgeFade.dissolve, startPoint: .trailing, endPoint: .leading)
                .frame(width: margin)
            Rectangle()
            LinearGradient(gradient: EdgeFade.dissolve, startPoint: .leading, endPoint: .trailing)
                .frame(width: margin)
        }
    }
}

extension EnvironmentValues {

    @Entry var isAboveFormBar = false
}

private struct HeadingAboveBar: ViewModifier {

    @Environment(\.isAboveFormBar) private var isAboveFormBar

    func body(content: Content) -> some View {
        let isAboveFormBar = isAboveFormBar
        content.scrollTransition(
            topLeading: .identity,
            bottomTrailing: .animated(AppMotion.ease(duration: AppMotion.Duration.segmentedThumb))
                .threshold(.visible(1))
        ) { heading, phase in
            heading.opacity(isAboveFormBar && phase == .bottomTrailing ? 0 : 1)
        }
    }
}

extension View {

    func headingAboveBar() -> some View {
        modifier(HeadingAboveBar())
    }

    func edgeFade(covered: CGFloat = 0, top: CGFloat = 0, bottom: EdgeFade.Bottom = .open) -> some View {
        mask { EdgeFade(covered: covered, top: top, bottom: bottom) }
    }

    func sideFade(within margin: CGFloat) -> some View {
        mask { SideFade(margin: margin) }
    }
}
