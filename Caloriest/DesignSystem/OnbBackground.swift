import SwiftUI

struct OnbBackground: View {

    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        GeometryReader { geo in
            ZStack {
                AppColor.Onb.bg

                ForEach(sceneryLayers(for: colorScheme).reversed()) { layer in
                    SceneryLayer(layer: layer, containerSize: geo.size)
                }
            }
        }
    }

    private func sceneryLayers(for scheme: ColorScheme) -> [SceneryLayerSpec] {
        switch scheme {
        case .dark:
            return [
                SceneryLayerSpec(
                    id: 0,
                    width: 1440,
                    height: 960,
                    centerXFraction: 0.12,
                    centerYFraction: 0.16,
                    innerColor: Color(.sRGB, red: 80.0 / 255.0, green: 100.0 / 255.0, blue: 130.0 / 255.0, opacity: 0.35),
                    outerStop: 0.60
                ),
                SceneryLayerSpec(
                    id: 1,
                    width: 1120,
                    height: 920,
                    centerXFraction: 0.88,
                    centerYFraction: 0.80,
                    innerColor: Color(.sRGB, red: 130.0 / 255.0, green: 110.0 / 255.0, blue: 95.0 / 255.0, opacity: 0.30),
                    outerStop: 0.60
                )
            ]
        default:
            return [
                SceneryLayerSpec(
                    id: 0,
                    width: 1440,
                    height: 960,
                    centerXFraction: 0.12,
                    centerYFraction: 0.16,
                    innerColor: Color(.sRGB, red: 185.0 / 255.0, green: 199.0 / 255.0, blue: 224.0 / 255.0, opacity: 0.45),
                    outerStop: 0.60
                ),
                SceneryLayerSpec(
                    id: 1,
                    width: 1120,
                    height: 920,
                    centerXFraction: 0.88,
                    centerYFraction: 0.80,
                    innerColor: Color(.sRGB, red: 235.0 / 255.0, green: 219.0 / 255.0, blue: 211.0 / 255.0, opacity: 0.55),
                    outerStop: 0.60
                ),
                SceneryLayerSpec(
                    id: 2,
                    width: 1120,
                    height: 920,
                    centerXFraction: 0.50,
                    centerYFraction: 0.50,
                    innerColor: Color(.sRGB, red: 143.0 / 255.0, green: 145.0 / 255.0, blue: 124.0 / 255.0, opacity: 0.18),
                    outerStop: 0.65
                )
            ]
        }
    }
}

private struct SceneryLayerSpec: Identifiable, Equatable {
    let id: Int
    let width: CGFloat
    let height: CGFloat
    let centerXFraction: CGFloat
    let centerYFraction: CGFloat
    let innerColor: Color
    let outerStop: Double
}

private struct SceneryLayer: View {
    let layer: SceneryLayerSpec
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
