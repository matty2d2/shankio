import Foundation
import UIKit
import ShankioCore

enum PDFExporter {
    private static let exportDirectoryName = "Scoresheets"

    static func makePDF(config: MatchConfig, events: [MatchEvent]) -> Data {
        let csv = ScoresheetExporter.csv(config: config, events: events)
        if let sheet = try? FIVBScoresheetMarker.marks(from: csv) {
            return FIVBScoresheetRenderer.render(sheet)
        }
        return FIVBScoresheetRenderer.makePDF(config: config, events: events)
    }

    static func legacyPlainPDFFromMarks(_ sheet: FIVBScoresheetMarks) -> Data {
        let config = MatchFactory.sampleIndoorMatch()
        _ = sheet
        return legacyPlainPDF(config: config, events: [])
    }

    /// Fallback when the bundled FIVB template is missing from the app target.
    static func legacyPlainPDF(config: MatchConfig, events: [MatchEvent]) -> Data {
        let page = CGRect(x: 0, y: 0, width: 612, height: 792)
        let renderer = UIGraphicsPDFRenderer(bounds: page)
        let text = ScoresheetExporter.plainTextScoresheet(config: config, events: events)
        let lines = text.components(separatedBy: "\n")

        return renderer.pdfData { context in
            var y: CGFloat = 36
            context.beginPage()
            let title = "Shankio Scoresheet (template missing)" as NSString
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
        let name = exportBaseName(home: config.home.name, away: config.away.name)
        return try write(data: data, filename: "\(name).pdf")
    }

    static func writeTemporaryCSV(config: MatchConfig, events: [MatchEvent]) throws -> URL {
        let csv = ScoresheetExporter.csv(config: config, events: events)
        let name = exportBaseName(home: config.home.name, away: config.away.name)
        return try write(text: csv, filename: "\(name).csv")
    }

    static func writePDF(config: MatchConfig, events: [MatchEvent]) throws -> URL {
        try writeTemporaryPDF(config: config, events: events)
    }

    static func writeCSV(config: MatchConfig, events: [MatchEvent]) throws -> URL {
        try writeTemporaryCSV(config: config, events: events)
    }

    private static func write(data: Data, filename: String) throws -> URL {
        let url = try exportURL(filename: filename)
        try data.write(to: url, options: .atomic)
        return url
    }

    private static func write(text: String, filename: String) throws -> URL {
        try write(data: Data(text.utf8), filename: filename)
    }

    private static func exportURL(filename: String) throws -> URL {
        let base = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first!
        let directory = base.appendingPathComponent(exportDirectoryName, isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let safe = sanitizeFilename(filename)
        return directory.appendingPathComponent(safe, isDirectory: false)
    }

    static func exportBaseName(home: String, away: String) -> String {
        "Shankio-\(slug(home))-vs-\(slug(away))"
    }

    static func sanitizeFilename(_ filename: String) -> String {
        let parts = filename.split(separator: ".", omittingEmptySubsequences: false)
        guard parts.count >= 2 else { return slug(String(filename)) }
        let ext = parts.last!
        let stem = parts.dropLast().joined(separator: ".")
        return "\(slug(stem)).\(ext)"
    }

    private static func slug(_ text: String) -> String {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        var result = ""
        result.reserveCapacity(trimmed.count)
        for scalar in trimmed.unicodeScalars {
            if CharacterSet.alphanumerics.contains(scalar) {
                result.unicodeScalars.append(scalar)
            } else if result.last != "-" {
                result.append("-")
            }
        }
        let collapsed = result.trimmingCharacters(in: CharacterSet(charactersIn: "-"))
        if collapsed.isEmpty { return "export" }
        return String(collapsed.prefix(80))
    }
}