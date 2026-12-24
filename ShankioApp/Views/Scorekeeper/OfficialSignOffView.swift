import SwiftUI
import UIKit
import ShankioCore

struct OfficialSignOffView: View {
    @Bindable var controller: MatchController

    @State private var sheetImage: UIImage?
    @State private var remarks = ""
    @State private var remarksSaveTask: Task<Void, Never>?

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                header
                Text("Check the full scoresheet, add or edit remarks, then collect official signatures.")
                    .font(.subheadline)
                    .foregroundStyle(ShankioTheme.textSecondary)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal)

                Group {
                    if let sheetImage {
                        Image(uiImage: sheetImage)
                            .resizable()
                            .scaledToFit()
                            .frame(maxWidth: .infinity)
                            .padding(8)
                    } else {
                        ProgressView("Preparing scoresheet")
                            .frame(maxWidth: .infinity, minHeight: 240)
                    }
                }
                .background(Color.white, in: RoundedRectangle(cornerRadius: 12))
                .padding(.horizontal)

                remarksEditor
                signatureSection

                HStack(spacing: 12) {
                    Button("Undo last action") {
                        controller.requestUndo()
                    }
                    .buttonStyle(.bordered)
                    .frame(maxWidth: .infinity, minHeight: 52)

                    Button("Sign off") {
                        commitRemarks()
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
        }
        .dismissKeyboardOnOutsideTap()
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
            scheduleRemarksSave(clamped)
        }
        .onDisappear {
            commitRemarks()
        }
        .onChange(of: controller.session?.config.officials) { _, _ in
            refreshPreview()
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

    private var signatureSection: some View {
        let roles = controller.config?.officials.namedApprovalOfficials ?? []
        return VStack(alignment: .leading, spacing: 8) {
            Text("Official signatures")
                .font(.headline)
            if roles.isEmpty {
                Text("No named officials to sign.")
                    .foregroundStyle(ShankioTheme.textSecondary)
            } else {
                signatureRow(left: roles.contains(.firstReferee) ? .firstReferee : nil,
                             right: roles.contains(.secondReferee) ? .secondReferee : nil)
                signatureRow(left: roles.contains(.scorer) ? .scorer : nil,
                             right: roles.contains(.assistantScorer) ? .assistantScorer : nil)
            }
        }
        .padding(.horizontal)
    }

    @ViewBuilder
    private func signatureRow(left: OfficialApprovalRole?, right: OfficialApprovalRole?) -> some View {
        if left != nil || right != nil {
            HStack(alignment: .top, spacing: 14) {
                if let left {
                    officialSignature(left)
                } else {
                    Color.clear.frame(maxWidth: .infinity)
                }
                Rectangle()
                    .fill(Color.white.opacity(0.28))
                    .frame(width: 1.5)
                    .padding(.vertical, 2)
                if let right {
                    officialSignature(right)
                } else {
                    Color.clear.frame(maxWidth: .infinity)
                }
            }
        }
    }

    private func officialSignature(_ role: OfficialApprovalRole) -> some View {
        FreeformSignatureSection(
            title: role.title,
            subtitle: officialName(role),
            signedPNG: controller.config?.officials.signaturePNG(for: role),
            onApprove: { data in
                controller.setOfficialSignature(role, png: data)
            },
            onClearApproved: {
                controller.setOfficialSignature(role, png: nil)
            }
        )
        .frame(maxWidth: .infinity, alignment: .leading)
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

    private func scheduleRemarksSave(_ value: String) {
        remarksSaveTask?.cancel()
        remarksSaveTask = Task { @MainActor in
            try? await Task.sleep(for: .seconds(1.5))
            guard !Task.isCancelled else { return }
            controller.updateRemarks(value)
            refreshPreview()
        }
    }

    private func commitRemarks() {
        remarksSaveTask?.cancel()
        remarksSaveTask = nil
        let clamped = ScoresheetRemarks.clamped(remarks)
        guard controller.config?.remarks != clamped else { return }
        controller.updateRemarks(clamped)
        refreshPreview()
    }

    private func refreshPreview() {
        guard let session = controller.session else {
            sheetImage = nil
            return
        }
        sheetImage = PDFExporter.fullScoresheetImage(config: session.config, events: session.events)
    }
}
