import PDFKit
import SwiftUI
import ShankioCore

struct SetScoresheetConfirmationView: View {
    @Bindable var controller: MatchController
    var onConfirm: () -> Void

    @State private var pdfData: Data?

    var body: some View {
        VStack(spacing: 12) {
            VStack(spacing: 4) {
                Text(title)
                    .font(.title2.bold())
                Text("Check the written set on the scoresheet. Undo the last action if something is wrong, or confirm to change sides.")
                    .font(.subheadline)
                    .foregroundStyle(ShankioTheme.textSecondary)
                    .multilineTextAlignment(.center)
            }
            .padding(.horizontal)

            Group {
                if let pdfData {
                    ScoresheetPDFView(data: pdfData)
                } else {
                    ProgressView("Preparing scoresheet")
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
            .background(Color.white, in: RoundedRectangle(cornerRadius: 12))
            .padding(.horizontal)

            HStack(spacing: 12) {
                Button("Undo last action") {
                    controller.undo()
                }
                .buttonStyle(.bordered)
                .frame(maxWidth: .infinity, minHeight: 52)

                Button(confirmTitle, action: onConfirm)
                    .buttonStyle(.borderedProminent)
                    .tint(ShankioTheme.amber)
                    .frame(maxWidth: .infinity, minHeight: 52)
            }
            .padding(.horizontal)
            .padding(.bottom, 8)
        }
        .padding(.top, 8)
        .onAppear(perform: refreshPDF)
        .onChange(of: controller.session?.events.count) { _, _ in
            refreshPDF()
        }
    }

    private var title: String {
        if controller.state?.phase == .complete {
            return "Match complete"
        }
        let setIndex = controller.state?.currentSet?.index ?? max((controller.state?.nextSetIndex ?? 2) - 1, 1)
        return "Set \(setIndex) complete"
    }

    private var confirmTitle: String {
        controller.state?.phase == .complete ? "Confirm scoresheet" : "Confirm change sides"
    }

    private func refreshPDF() {
        guard let session = controller.session else {
            pdfData = nil
            return
        }
        pdfData = PDFExporter.makePDF(config: session.config, events: session.events)
    }
}

private struct ScoresheetPDFView: UIViewRepresentable {
    let data: Data

    func makeUIView(context: Context) -> PDFView {
        let view = PDFView()
        view.autoScales = true
        view.displayMode = .singlePageContinuous
        view.displayDirection = .vertical
        view.backgroundColor = .white
        view.document = PDFDocument(data: data)
        return view
    }

    func updateUIView(_ uiView: PDFView, context: Context) {
        uiView.document = PDFDocument(data: data)
        uiView.autoScales = true
    }
}
