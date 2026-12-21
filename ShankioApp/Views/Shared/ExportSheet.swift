import SwiftUI
import ShankioCore

struct ExportSheet: View {
    @Bindable var controller: MatchController
    @Environment(\.dismiss) private var dismiss

    @State private var previewDocument: ExportedDocument?
    @State private var shareDocument: ExportedDocument?
    @State private var errorMessage: String?

    var body: some View {
        NavigationStack {
            VStack(spacing: 16) {
                Text("Export the chronological ledger for stats or the official table.")
                    .foregroundStyle(ShankioTheme.textSecondary)
                    .multilineTextAlignment(.center)

                exportActions(title: "PDF scoresheet", prepare: preparePDF)
                exportActions(title: "CSV event log", prepare: prepareCSV)

                if let errorMessage {
                    Text(errorMessage)
                        .foregroundStyle(ShankioTheme.danger)
                        .multilineTextAlignment(.center)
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
            .sheet(item: $previewDocument) { document in
                NavigationStack {
                    DocumentQuickLook(url: document.url)
                        .ignoresSafeArea()
                        .navigationTitle(document.title)
                        .navigationBarTitleDisplayMode(.inline)
                        .toolbar {
                            ToolbarItem(placement: .cancellationAction) {
                                Button("Done") { previewDocument = nil }
                            }
                            ToolbarItem(placement: .primaryAction) {
                                Button("Share") {
                                    previewDocument = nil
                                    shareDocument = document
                                }
                            }
                        }
                }
            }
            .sheet(item: $shareDocument) { document in
                ActivityShareSheet(items: [document.url])
            }
        }
    }

    @ViewBuilder
    private func exportActions(title: String, prepare: @escaping () -> ExportedDocument?) -> some View {
        VStack(spacing: 8) {
            Text(title)
                .font(.headline)
                .frame(maxWidth: .infinity, alignment: .leading)
            HStack(spacing: 10) {
                Button("Preview") {
                    errorMessage = nil
                    if let document = prepare() {
                        previewDocument = document
                    }
                }
                .buttonStyle(.borderedProminent)
                .tint(ShankioTheme.amber)
                .frame(maxWidth: .infinity, minHeight: 48)

                Button("Share") {
                    errorMessage = nil
                    if let document = prepare() {
                        shareDocument = document
                    }
                }
                .buttonStyle(.bordered)
                .frame(maxWidth: .infinity, minHeight: 48)
            }
        }
        .padding()
        .background(ShankioTheme.surface, in: RoundedRectangle(cornerRadius: 14))
    }

    private func preparePDF() -> ExportedDocument? {
        guard let session = controller.session else { return nil }
        do {
            let url = try PDFExporter.writePDF(config: session.config, events: session.events)
            guard FileManager.default.fileExists(atPath: url.path) else {
                errorMessage = "PDF file was not created."
                return nil
            }
            return ExportedDocument(url: url, title: url.deletingPathExtension().lastPathComponent)
        } catch {
            errorMessage = "PDF export failed: \(error.localizedDescription)"
            return nil
        }
    }

    private func prepareCSV() -> ExportedDocument? {
        guard let session = controller.session else { return nil }
        do {
            let url = try PDFExporter.writeCSV(config: session.config, events: session.events)
            guard FileManager.default.fileExists(atPath: url.path) else {
                errorMessage = "CSV file was not created."
                return nil
            }
            return ExportedDocument(url: url, title: url.deletingPathExtension().lastPathComponent)
        } catch {
            errorMessage = "CSV export failed: \(error.localizedDescription)"
            return nil
        }
    }
}