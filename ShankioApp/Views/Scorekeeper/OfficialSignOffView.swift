import SwiftUI
import ShankioCore

struct OfficialSignOffView: View {
    @Bindable var controller: MatchController

    @State private var sheetImage: UIImage?
    @State private var remarks = ""
    @State private var signingRole: OfficialApprovalRole?

    var body: some View {
        VStack(spacing: 12) {
            header
            Text("Check the full scoresheet, add or edit remarks, then collect official signatures.")
                .font(.subheadline)
                .foregroundStyle(ShankioTheme.textSecondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal)

            Group {
                if let sheetImage {
                    ScrollView([.horizontal, .vertical]) {
                        Image(uiImage: sheetImage)
                            .resizable()
                            .scaledToFit()
                            .frame(minWidth: 720)
                            .padding(8)
                    }
                } else {
                    ProgressView("Preparing scoresheet")
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
            .background(Color.white, in: RoundedRectangle(cornerRadius: 12))
            .padding(.horizontal)
            .frame(maxHeight: .infinity)

            remarksEditor
            signatureRow

            HStack(spacing: 12) {
                Button("Undo last action") {
                    controller.requestUndo()
                }
                .buttonStyle(.bordered)
                .frame(maxWidth: .infinity, minHeight: 52)

                Button("Sign off") {
                    controller.updateRemarks(remarks)
                    controller.completeOfficialSignOff()
                }
                .buttonStyle(.borderedProminent)
                .tint(ShankioTheme.amber)
                .frame(maxWidth: .infinity, minHeight: 52)
                .disabled(!canSignOff)
            }
            .padding(.horizontal)
            .padding(.bottom, 8)
        }
        .padding(.top, 8)
        .undoTimingConfirmation(controller)
        .onAppear {
            remarks = ScoresheetRemarks.clamped(controller.config?.remarks ?? "")
            refreshPreview()
        }
        .onChange(of: remarks) { _, value in
            let clamped = ScoresheetRemarks.clamped(value)
            if clamped != value {
                remarks = clamped
                return
            }
            controller.updateRemarks(clamped)
            refreshPreview()
        }
        .onChange(of: controller.session?.config.officials) { _, _ in
            refreshPreview()
        }
        .sheet(item: $signingRole) { role in
            OfficialSignatureView(role: role, name: officialName(role)) { data in
                controller.setOfficialSignature(role, png: data)
            }
        }
    }

    private var header: some View {
        VStack(spacing: 4) {
            Text("Official sign-off")
                .font(.title2.bold())
            if let session = controller.session, let winner = session.state.winner {
                Text("\(session.config.team(winner).name) wins the match")
                    .font(.title3.weight(.semibold))
            }
        }
        .padding(.horizontal)
    }

    private var remarksEditor: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Remarks")
                .font(.headline)
            TextEditor(text: $remarks)
                .frame(minHeight: 120, maxHeight: 148)
                .scrollContentBackground(.hidden)
                .padding(8)
                .background(ShankioTheme.surfaceRaised, in: RoundedRectangle(cornerRadius: 10))
        }
        .padding(.horizontal)
    }

    private var signatureRow: some View {
        let roles = controller.config?.officials.namedApprovalOfficials ?? []
        return VStack(alignment: .leading, spacing: 8) {
            Text("Official signatures")
                .font(.headline)
            if roles.isEmpty {
                Text("No named officials to sign.")
                    .foregroundStyle(ShankioTheme.textSecondary)
            } else {
                ForEach(roles) { role in
                    Button {
                        signingRole = role
                    } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(role.title)
                                    .font(.subheadline.weight(.semibold))
                                Text(officialName(role))
                                    .font(.footnote)
                                    .foregroundStyle(ShankioTheme.textSecondary)
                            }
                            Spacer()
                            Text(controller.config?.officials.signaturePNG(for: role) == nil ? "Sign" : "Signed")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(
                                    controller.config?.officials.signaturePNG(for: role) == nil
                                        ? ShankioTheme.amber
                                        : ShankioTheme.success
                                )
                        }
                        .padding(12)
                        .background(ShankioTheme.surface, in: RoundedRectangle(cornerRadius: 10))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(.horizontal)
    }

    private var canSignOff: Bool {
        controller.config?.officials.hasRequiredOfficialSignatures ?? false
    }

    private func officialName(_ role: OfficialApprovalRole) -> String {
        guard let officials = controller.config?.officials else { return "" }
        switch role {
        case .firstReferee: return officials.firstReferee
        case .secondReferee: return officials.secondReferee
        case .scorer: return officials.scorer
        case .assistantScorer: return officials.assistantScorer
        }
    }

    private func refreshPreview() {
        guard let session = controller.session else {
            sheetImage = nil
            return
        }
        sheetImage = PDFExporter.fullScoresheetImage(config: session.config, events: session.events)
    }
}

private struct OfficialSignatureView: View {
    let role: OfficialApprovalRole
    let name: String
    var onSign: (Data) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var strokes: [[CGPoint]] = []
    @State private var padSize: CGSize = CGSize(width: 320, height: 140)

    var body: some View {
        NavigationStack {
            VStack(spacing: 12) {
                Text("\(name) signs as \(role.title.lowercased()).")
                    .font(.subheadline)
                    .foregroundStyle(ShankioTheme.textSecondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal)

                SignaturePadView(strokes: $strokes)
                    .frame(height: 180)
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
                    .padding(.horizontal)

                Spacer()
            }
            .padding(.top, 16)
            .shankioScreen()
            .navigationTitle(role.title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .primaryAction) {
                    Button("Clear") { strokes = [] }
                        .disabled(strokes.isEmpty)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save() }
                        .fontWeight(.semibold)
                        .disabled(strokes.allSatisfy { $0.count < 2 })
                }
            }
        }
    }

    private func save() {
        guard let data = SignaturePadView.pngData(strokes: strokes, size: padSize) else { return }
        onSign(data)
        dismiss()
    }
}
