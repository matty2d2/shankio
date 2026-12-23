import SwiftUI

struct TShirtShape: Shape {
    func path(in rect: CGRect) -> Path {
        let w = rect.width
        let h = rect.height
        var path = Path()

        path.move(to: CGPoint(x: rect.minX + w * 0.30, y: rect.minY + h * 0.10))
        path.addLine(to: CGPoint(x: rect.minX + w * 0.18, y: rect.minY + h * 0.16))
        path.addLine(to: CGPoint(x: rect.minX + w * 0.02, y: rect.minY + h * 0.34))
        path.addLine(to: CGPoint(x: rect.minX + w * 0.16, y: rect.minY + h * 0.46))
        path.addLine(to: CGPoint(x: rect.minX + w * 0.24, y: rect.minY + h * 0.38))
        path.addLine(to: CGPoint(x: rect.minX + w * 0.24, y: rect.minY + h * 0.96))
        path.addLine(to: CGPoint(x: rect.minX + w * 0.76, y: rect.minY + h * 0.96))
        path.addLine(to: CGPoint(x: rect.minX + w * 0.76, y: rect.minY + h * 0.38))
        path.addLine(to: CGPoint(x: rect.minX + w * 0.84, y: rect.minY + h * 0.46))
        path.addLine(to: CGPoint(x: rect.minX + w * 0.98, y: rect.minY + h * 0.34))
        path.addLine(to: CGPoint(x: rect.minX + w * 0.82, y: rect.minY + h * 0.16))
        path.addLine(to: CGPoint(x: rect.minX + w * 0.70, y: rect.minY + h * 0.10))
        path.addQuadCurve(
            to: CGPoint(x: rect.minX + w * 0.30, y: rect.minY + h * 0.10),
            control: CGPoint(x: rect.midX, y: rect.minY + h * 0.28)
        )
        path.closeSubpath()
        return path
    }
}

struct LineupJerseyView: View {
    let jerseyNumber: Int?
    let name: String
    var highlighted: Bool = false
    var width: CGFloat = 78
    var height: CGFloat = 78

    var body: some View {
        ZStack {
            TShirtShape()
                .fill(highlighted ? ShankioTheme.amber.opacity(0.28) : Color.white.opacity(0.06))
            TShirtShape()
                .stroke(highlighted ? ShankioTheme.amber : Color.white.opacity(0.55), lineWidth: 1.6)

            VStack(spacing: 1) {
                Text(jerseyNumber.map(String.init) ?? "–")
                    .font(width < 70 ? .headline.bold() : .title3.bold())
                    .foregroundStyle(jerseyNumber == nil ? ShankioTheme.textSecondary : .white)
                if !name.isEmpty {
                    Text(name)
                        .font(.caption2.weight(.semibold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                        .foregroundStyle(.white)
                        .padding(.horizontal, 8)
                }
            }
            .offset(y: height * 0.08)
        }
        .frame(width: width, height: height)
    }
}
