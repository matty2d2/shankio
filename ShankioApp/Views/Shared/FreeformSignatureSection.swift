import SwiftUI
import UIKit

struct FreeformSignatureSection: View {
    let title: String
    var subtitle: String? = nil
    let signedPNG: Data?
    var onApprove: (Data) -> Void
    var onClearApproved: () -> Void

    @State private var strokes: [[CGPoint]] = []
    @State private var padSize = CGSize(width: 320, height: 140)

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline, spacing: 2) {
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 2) {
                        Text(title)
                        Text("*")
                            .foregroundStyle(ShankioTheme.amber)
                    }
                    if let subtitle, !subtitle.isEmpty {
                        Text(subtitle)
                            .font(.footnote)
                            .foregroundStyle(ShankioTheme.textSecondary)
                    }
                }
                Spacer()
                if signedPNG != nil, strokes.isEmpty {
                    Text("Signed")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(ShankioTheme.success)
                }
            }
            .font(.subheadline.weight(.semibold))

            ZStack {
                SignaturePadView(strokes: $strokes)
                    .allowsHitTesting(signedPNG == nil)
                if strokes.isEmpty, let signedPNG, let image = UIImage(data: signedPNG) {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFit()
                        .padding(8)
                        .allowsHitTesting(false)
                }
            }
            .frame(height: 140)
            .overlay(
                GeometryReader { proxy in
                    Color.clear
                        .onAppear { padSize = proxy.size }
                        .onChange(of: proxy.size) { _, size in
                            padSize = size
                        }
                }
                .allowsHitTesting(false)
            )

            HStack(spacing: 12) {
                Button("Clear") {
                    strokes = []
                    if signedPNG != nil {
                        onClearApproved()
                    }
                }
                .buttonStyle(.bordered)
                .disabled(strokes.isEmpty && signedPNG == nil)

                Button("Approve") {
                    approve()
                }
                .buttonStyle(.borderedProminent)
                .tint(ShankioTheme.amber)
                .disabled(signedPNG != nil || strokes.allSatisfy { $0.count < 2 })
            }
        }
        .padding(12)
        .background(ShankioTheme.surface, in: RoundedRectangle(cornerRadius: 12))
    }

    private func approve() {
        guard let data = SignaturePadView.pngData(strokes: strokes, size: padSize) else { return }
        onApprove(data)
        strokes = []
    }
}
