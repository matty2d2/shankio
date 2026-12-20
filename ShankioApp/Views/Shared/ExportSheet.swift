import SwiftUI
import ShankioCore

struct ExportSheet: View {
    @Bindable var controller: MatchController
    @Environment(\.dismiss) private var dismiss
    @State private var shareURL: URL?
    @State private var errorMessage: String?

    var body: some View {
        NavigationStack {
            VStack(spacing: 16) {
                Text("Export the chronological ledger for stats or the official table.")
                    .foregroundStyle(ShankioTheme.textSecondary)
                    .multilineTextAlignment(.center)
                Button("Prepare PDF scoresheet") { exportPDF() }
                    .buttonStyle(.borderedProminent)
                    .tint(ShankioTheme.amber)
                    .frame(maxWidth: .infinity, minHeight: 52)
                Button("Prepare CSV event log") { exportCSV() }
                    .buttonStyle(.bordered)
                    .frame(maxWidth: .infinity, minHeight: 52)
                if let shareURL {
                    ShareLink(item: shareURL) {
                        Label("Share \(shareURL.lastPathComponent)", systemImage: "square.and.arrow.up")
                            .frame(maxWidth: .infinity, minHeight: 52)
                    }
                    .buttonStyle(.borderedProminent)
                }
                if let errorMessage {
                    Text(errorMessage).foregroundStyle(ShankioTheme.danger)
                }
                Spacer()
            }
            .padding()
            .shankioScreen()
            .navigationTitle("Export")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }

    private func exportPDF() {
        guard let session = controller.session else { return }
        do {
            shareURL = try PDFExporter.writeTemporaryPDF(config: session.config, events: session.events)
        } catch {
            errorMessage = "PDF export failed."
        }
    }

    private func exportCSV() {
        guard let session = controller.session else { return }
        do {
            shareURL = try PDFExporter.writeTemporaryCSV(config: session.config, events: session.events)
        } catch {
            errorMessage = "CSV export failed."
        }
    }
}
