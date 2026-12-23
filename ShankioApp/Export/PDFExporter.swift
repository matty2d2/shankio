import Foundation
import PDFKit
import UIKit
import ShankioCore

enum PDFExporter {
    private static let exportDirectoryName = "Scoresheets"

    static func confirmationSetImage(config: MatchConfig, events: [MatchEvent], setIndex: Int) -> UIImage? {
        let data = makePDF(config: config, events: events)
        guard let document = PDFDocument(data: data), let page = document.page(at: 0) else { return nil }
        let pageBounds = page.bounds(for: .mediaBox)
        let scale: CGFloat = 2
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = scale
        format.opaque = true
        let renderer = UIGraphicsImageRenderer(size: pageBounds.size, format: format)
        let pageImage = renderer.image { context in
            UIColor.white.setFill()
            context.fill(pageBounds)
            context.cgContext.saveGState()
            context.cgContext.translateBy(x: 0, y: pageBounds.height)
            context.cgContext.scaleBy(x: 1, y: -1)
            page.draw(with: .mediaBox, to: context.cgContext)
            context.cgContext.restoreGState()
        }
        let crop = FIVBScoresheetLayout.confirmationCrop(set: setIndex)
        let scaled = CGRect(
            x: crop.minX * scale,
            y: crop.minY * scale,
            width: crop.width * scale,
            height: crop.height * scale
        ).integral
        guard let cgImage = pageImage.cgImage?.cropping(to: scaled) else { return pageImage }
        return UIImage(cgImage: cgImage, scale: scale, orientation: .up)
    }

    static func approvalRosterImage(config: MatchConfig) -> UIImage? {
        let data = FIVBScoresheetRenderer.render(FIVBScoresheetMarker.marks(config: config, events: []))
        guard let document = PDFDocument(data: data), let page = document.page(at: 0) else { return nil }
        let pageBounds = page.bounds(for: .mediaBox)
        let scale: CGFloat = 2
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = scale
        format.opaque = true
        let renderer = UIGraphicsImageRenderer(size: pageBounds.size, format: format)
        let pageImage = renderer.image { context in
            UIColor.white.setFill()
            context.fill(pageBounds)
            context.cgContext.saveGState()
            context.cgContext.translateBy(x: 0, y: pageBounds.height)
            context.cgContext.scaleBy(x: 1, y: -1)
            page.draw(with: .mediaBox, to: context.cgContext)
            context.cgContext.restoreGState()
        }
        let crop = FIVBScoresheetLayout.approvalCrop
        let scaled = CGRect(
            x: crop.minX * scale,
            y: crop.minY * scale,
            width: crop.width * scale,
            height: crop.height * scale
        ).integral
        guard let cgImage = pageImage.cgImage?.cropping(to: scaled) else { return pageImage }
        return UIImage(cgImage: cgImage, scale: scale, orientation: .up)
    }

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