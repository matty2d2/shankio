import Foundation
import UIKit
import ShankioCore

enum PDFExporter {
    static func makePDF(config: MatchConfig, events: [MatchEvent]) -> Data {
        let page = CGRect(x: 0, y: 0, width: 612, height: 792)
        let renderer = UIGraphicsPDFRenderer(bounds: page)
        let text = ScoresheetExporter.plainTextScoresheet(config: config, events: events)
        let lines = text.components(separatedBy: "\n")

        return renderer.pdfData { context in
            var y: CGFloat = 36
            context.beginPage()
            let title = "Shankio Scoresheet" as NSString
            title.draw(at: CGPoint(x: 36, y: y), withAttributes: [
                .font: UIFont.boldSystemFont(ofSize: 20),
                .foregroundColor: UIColor.black
            ])
            y += 32

            for line in lines {
                if y > 750 {
                    context.beginPage()
                    y = 36
                }
                (line as NSString).draw(at: CGPoint(x: 36, y: y), withAttributes: [
                    .font: UIFont.monospacedSystemFont(ofSize: 10, weight: .regular),
                    .foregroundColor: UIColor.darkGray
                ])
                y += 14
            }
        }
    }

    static func writeTemporaryPDF(config: MatchConfig, events: [MatchEvent]) throws -> URL {
        let data = makePDF(config: config, events: events)
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("Shankio-\(config.home.name)-vs-\(config.away.name).pdf")
        try data.write(to: url, options: .atomic)
        return url
    }

    static func writeTemporaryCSV(config: MatchConfig, events: [MatchEvent]) throws -> URL {
        let csv = ScoresheetExporter.csv(config: config, events: events)
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("Shankio-\(config.home.name)-vs-\(config.away.name).csv")
        try csv.write(to: url, atomically: true, encoding: .utf8)
        return url
    }
}
