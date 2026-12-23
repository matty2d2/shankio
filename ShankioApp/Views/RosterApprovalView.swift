import SwiftUI
import ShankioCore

enum RosterApprovalRole: String, Identifiable {
    case homeCaptain
    case homeCoach
    case awayCaptain
    case awayCoach

    var id: String { rawValue }

    var title: String {
        switch self {
        case .homeCaptain: return "Home team captain"
        case .homeCoach: return "Home team coach"
        case .awayCaptain: return "Away team captain"
        case .awayCoach: return "Away team coach"
        }
    }
}

struct RosterApprovalView: View {
    let role: RosterApprovalRole
    let config: MatchConfig
    var onApprove: (Data) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var sheetImage: UIImage?
    @State private var strokes: [[CGPoint]] = []
    @State private var padSize: CGSize = CGSize(width: 320, height: 140)

    var body: some View {
        NavigationStack {
            VStack(spacing: 12) {
                Text("Check the filled players, officials, and signatures on the scoresheet, then sign below.")
                    .font(.subheadline)
                    .foregroundStyle(ShankioTheme.textSecondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal)

                Group {
                    if let sheetImage {
                        Image(uiImage: sheetImage)
                            .resizable()
                            .scaledToFit()
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                            .padding(8)
                    } else {
                        ProgressView("Preparing scoresheet")
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                    }
                }
                .background(Color.white, in: RoundedRectangle(cornerRadius: 12))
                .padding(.horizontal)

                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("Sign here")
                            .font(.headline)
                        Spacer()
                        Button("Clear") { strokes = [] }
                            .disabled(strokes.isEmpty)
                    }
                    SignaturePadView(strokes: $strokes)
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
                }
                .padding(.horizontal)
                .padding(.bottom, 8)
            }
            .padding(.top, 8)
            .shankioScreen()
            .navigationTitle(role.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Approve") { approve() }
                        .fontWeight(.semibold)
                        .disabled(strokes.allSatisfy { $0.count < 2 })
                }
            }
            .onAppear {
                sheetImage = PDFExporter.approvalRosterImage(config: config)
            }
        }
    }

    private func approve() {
        guard let data = SignaturePadView.pngData(strokes: strokes, size: padSize) else { return }
        onApprove(data)
        dismiss()
    }
}
