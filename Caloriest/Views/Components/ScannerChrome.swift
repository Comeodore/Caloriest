import SwiftUI

struct ScanPrimaryButton: View {

    let title: String
    let fullWidth: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            label
                .background(
                    Capsule(style: .continuous)
                        .fill(AppColor.accentCta)
                )
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder
    private var label: some View {
        if fullWidth {
            Text(title)
                .font(AppFont.rowTitle)
                .foregroundStyle(AppColor.textOnAccent)
                .frame(maxWidth: .infinity, minHeight: 50)
        } else {
            Text(title)
                .font(AppFont.rowTitle)
                .foregroundStyle(AppColor.textOnAccent)
                .padding(.horizontal, 20)
                .padding(.vertical, 10)
        }
    }
}

struct ScanSecondaryButton: View {

    let title: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(AppFont.rowTitle)
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity, minHeight: 50)
                .background(
                    Capsule(style: .continuous)
                        .fill(Color.white.opacity(0.12))
                )
        }
        .buttonStyle(.plain)
    }
}

struct ScanMacrosRow: View {

    let protein: Double
    let fat: Double
    let carbs: Double

    var body: some View {
        HStack(spacing: 0) {
            column(tint: AppColor.accentProtein, label: "Protein", value: protein)
            column(tint: AppColor.accentFat, label: "Fat", value: fat)
            column(tint: AppColor.accentCarbs, label: "Carbs", value: carbs)
        }
    }

    private func column(tint: Color, label: String, value: Double) -> some View {
        VStack(spacing: 4) {
            HStack(spacing: 6) {
                Circle()
                    .fill(tint)
                    .frame(width: 8, height: 8)
                Text(label)
                    .font(AppFont.footnote)
                    .foregroundStyle(Color.white.opacity(0.7))
            }
            Text("\(MacroFormat.grams(value)) g")
                .font(.system(size: 15, weight: .semibold, design: .rounded).monospacedDigit())
                .foregroundStyle(.white)
        }
        .frame(maxWidth: .infinity)
    }
}

struct ScannerCornersOverlay: View {

    var body: some View {
        ZStack {
            corner(alignment: .topLeading, rotation: 0)
            corner(alignment: .topTrailing, rotation: 90)
            corner(alignment: .bottomTrailing, rotation: 180)
            corner(alignment: .bottomLeading, rotation: 270)
        }
        .frame(width: 270, height: 160)
    }

    private func corner(alignment: Alignment, rotation: Double) -> some View {
        ScannerCornerShape()
            .stroke(Color.white, style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))
            .frame(width: 26, height: 26)
            .rotationEffect(.degrees(rotation))
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: alignment)
    }
}

struct ScannerCornerShape: Shape {

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let radius: CGFloat = 8
        path.move(to: CGPoint(x: rect.minX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.minY + radius))
        path.addArc(
            tangent1End: CGPoint(x: rect.minX, y: rect.minY),
            tangent2End: CGPoint(x: rect.minX + radius, y: rect.minY),
            radius: radius
        )
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        return path
    }
}
