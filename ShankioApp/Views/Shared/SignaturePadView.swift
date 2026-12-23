import SwiftUI
import UIKit

struct SignaturePadView: View {
    @Binding var strokes: [[CGPoint]]
    @State private var current: [CGPoint] = []

    var body: some View {
        Canvas { context, _ in
            for stroke in strokes + (current.isEmpty ? [] : [current]) {
                guard let first = stroke.first else { continue }
                var path = Path()
                path.move(to: first)
                for point in stroke.dropFirst() {
                    path.addLine(to: point)
                }
                context.stroke(path, with: .color(.black), style: StrokeStyle(lineWidth: 2.4, lineCap: .round, lineJoin: .round))
            }
        }
        .background(Color.white)
        .gesture(
            DragGesture(minimumDistance: 0)
                .onChanged { value in
                    current.append(value.location)
                }
                .onEnded { _ in
                    if !current.isEmpty {
                        strokes.append(current)
                    }
                    current = []
                }
        )
        .overlay(
            RoundedRectangle(cornerRadius: 4)
                .stroke(Color.black.opacity(0.2), lineWidth: 1)
        )
    }

    static func pngData(strokes: [[CGPoint]], size: CGSize) -> Data? {
        guard size.width > 1, size.height > 1, strokes.contains(where: { $0.count > 1 }) else { return nil }
        let format = UIGraphicsImageRendererFormat.default()
        format.opaque = false
        format.scale = 2
        let renderer = UIGraphicsImageRenderer(size: size, format: format)
        let image = renderer.image { _ in
            UIColor.clear.setFill()
            UIRectFill(CGRect(origin: .zero, size: size))
            UIColor.black.setStroke()
            for stroke in strokes {
                guard let first = stroke.first else { continue }
                let path = UIBezierPath()
                path.lineWidth = 2.4
                path.lineCapStyle = .round
                path.lineJoinStyle = .round
                path.move(to: first)
                for point in stroke.dropFirst() {
                    path.addLine(to: point)
                }
                path.stroke()
            }
        }
        return image.pngData()
    }
}
