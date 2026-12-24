import QuickLook
import SwiftUI
import UIKit

struct ActivityShareSheet: UIViewControllerRepresentable {
    let items: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        let controller = UIActivityViewController(activityItems: items, applicationActivities: nil)
        controller.popoverPresentationController?.sourceView = controller.view
        return controller
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {
        uiViewController.popoverPresentationController?.sourceView = uiViewController.view
    }
}

struct DocumentPreviewSheet: View {
    let document: ExportedDocument
    var onDone: () -> Void
    @State private var showShare = false

    var body: some View {
        NavigationStack {
            DocumentQuickLook(url: document.url)
                .ignoresSafeArea()
                .navigationTitle(document.title)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Done", action: onDone)
                    }
                    ToolbarItem(placement: .primaryAction) {
                        Button("Share") { showShare = true }
                    }
                }
        }
        .sheet(isPresented: $showShare) {
            ActivityShareSheet(items: [document.url])
        }
    }
}

struct DocumentQuickLook: UIViewControllerRepresentable {
    let url: URL

    func makeUIViewController(context: Context) -> QLPreviewController {
        let controller = QLPreviewController()
        controller.dataSource = context.coordinator
        return controller
    }

    func updateUIViewController(_ uiViewController: QLPreviewController, context: Context) {
        context.coordinator.url = url
        uiViewController.reloadData()
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(url: url)
    }

    final class Coordinator: NSObject, QLPreviewControllerDataSource {
        var url: URL

        init(url: URL) {
            self.url = url
        }

        func numberOfPreviewItems(in controller: QLPreviewController) -> Int { 1 }

        func previewController(_ controller: QLPreviewController, previewItemAt index: Int) -> QLPreviewItem {
            url as NSURL
        }
    }
}

struct ExportedDocument: Identifiable {
    let id = UUID()
    let url: URL
    let title: String
}