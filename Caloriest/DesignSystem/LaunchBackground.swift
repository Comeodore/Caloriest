import SwiftUI

struct LaunchBackground: View {

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        GeometryReader { geo in
            ZStack {
                AppColor.Onb.bg

                ForEach(sceneryLayers(for: colorScheme).reversed()) { layer in
                    LaunchSceneryLayer(layer: layer, containerSize: geo.size)
                }
            }
        }
    }

    private func sceneryLayers(for scheme: ColorScheme) -> [LaunchSceneryLayerSpec] {
        switch scheme {
        case .dark:
            [
                LaunchSceneryLayerSpec(
                    id: 0,
                    width: 1440,
                    height: 1200,
                    centerXFraction: 0.22,
                    centerYFraction: 0.16,
                    innerColor: Color(.sRGB, red: 80.0 / 255.0, green: 100.0 / 255.0, blue: 130.0 / 255.0, opacity: 0.38),
                    outerStop: 0.62
                ),
                LaunchSceneryLayerSpec(
                    id: 1,
                    width: 1280,
                    height: 1120,
                    centerXFraction: 0.84,
                    centerYFraction: 0.86,
                    innerColor: Color(.sRGB, red: 130.0 / 255.0, green: 110.0 / 255.0, blue: 95.0 / 255.0, opacity: 0.32),
                    outerStop: 0.62
                )
            ]
        default:
            [
                LaunchSceneryLayerSpec(
                    id: 0,
                    width: 1440,
                    height: 1200,
                    centerXFraction: 0.22,
                    centerYFraction: 0.16,
                    innerColor: Color(.sRGB, red: 185.0 / 255.0, green: 199.0 / 255.0, blue: 224.0 / 255.0, opacity: 0.55),
                    outerStop: 0.62
                ),
                LaunchSceneryLayerSpec(
                    id: 1,
                    width: 1280,
                    height: 1120,
                    centerXFraction: 0.84,
                    centerYFraction: 0.86,
                    innerColor: Color(.sRGB, red: 235.0 / 255.0, green: 219.0 / 255.0, blue: 211.0 / 255.0, opacity: 0.65),
                    outerStop: 0.62
                ),
                LaunchSceneryLayerSpec(
                    id: 2,
                    width: 1280,
                    height: 1040,
                    centerXFraction: 0.50,
                    centerYFraction: 0.52,
                    innerColor: Color(.sRGB, red: 143.0 / 255.0, green: 145.0 / 255.0, blue: 124.0 / 255.0, opacity: 0.16),
                    outerStop: 0.70
                )
            ]
        }
    }
}

private struct LaunchSceneryLayerSpec: Identifiable, Equatable {

    let id: Int
    let width: CGFloat
    let height: CGFloat
    let centerXFraction: CGFloat
    let centerYFraction: CGFloat
    let innerColor: Color
    let outerStop: Double
}

private struct LaunchSceneryLayer: View {

    let layer: LaunchSceneryLayerSpec
    let containerSize: CGSize

    var body: some View {
        Rectangle()
            .fill(
                EllipticalGradient(
                    stops: [
                        Gradient.Stop(color: layer.innerColor, location: 0.0),
                        Gradient.Stop(color: layer.innerColor.opacity(0.0), location: layer.outerStop)
                    ],
                    center: .center
                )
            )
            .frame(width: layer.width, height: layer.height)
            .position(
                x: containerSize.width * layer.centerXFraction,
                y: containerSize.height * layer.centerYFraction
            )
            .allowsHitTesting(false)
    }
}
