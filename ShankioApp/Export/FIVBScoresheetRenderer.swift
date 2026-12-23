import PDFKit
import ShankioCore
import UIKit

enum FIVBScoresheetRenderer {
    private static let templateName = "FIVB-Volleyball-Scoresheet-A3-template"

    static func makePDF(config: MatchConfig, events: [MatchEvent]) -> Data {
        let csv = ScoresheetExporter.csv(config: config, events: events)
        let sheet: FIVBScoresheetMarks
        do {
            sheet = try FIVBScoresheetMarker.marks(from: csv)
        } catch {
            sheet = FIVBScoresheetMarker.marks(config: config, events: events)
        }
        return render(sheet)
    }

    static func render(_ sheet: FIVBScoresheetMarks) -> Data {
        guard let templateURL = templateURL(),
              let template = PDFDocument(url: templateURL),
              let page = template.page(at: 0)
        else {
            return PDFExporter.legacyPlainPDFFromMarks(sheet)
        }

        let bounds = page.bounds(for: .mediaBox)
        let renderer = UIGraphicsPDFRenderer(bounds: bounds)
        return renderer.pdfData { context in
            drawTemplatePage(page, in: context, bounds: bounds)
            draw(sheet)

            if let instructions = template.page(at: 1) {
                drawTemplatePage(instructions, in: context, bounds: instructions.bounds(for: .mediaBox))
            }
        }
    }

    private static func drawTemplatePage(_ page: PDFPage, in context: UIGraphicsPDFRendererContext, bounds: CGRect) {
        context.beginPage(withBounds: bounds, pageInfo: [:])
        let cg = context.cgContext
        cg.saveGState()
        cg.translateBy(x: 0, y: bounds.height)
        cg.scaleBy(x: 1, y: -1)
        page.draw(with: .mediaBox, to: cg)
        cg.restoreGState()
    }

    private static func templateURL() -> URL? {
        let bundle = Bundle.main
        if let url = bundle.url(forResource: templateName, withExtension: "pdf") { return url }
        if let url = bundle.url(forResource: templateName, withExtension: "pdf", subdirectory: "Resources") { return url }
        return nil
    }

    private static func draw(_ sheet: FIVBScoresheetMarks) {
        let font = UIFont.systemFont(ofSize: 8, weight: .semibold)
        let small = UIFont.systemFont(ofSize: 7, weight: .medium)
        var leftTeamBySet: [Int: TeamSide] = [:]

        for mark in sheet.marks {
            if case let .teamOnSide(set, left, afterChange) = mark, !afterChange {
                leftTeamBySet[set] = left
            }
        }

        for text in sheet.texts {
            switch text.anchor {
            case .date:
                drawDateDigits(text.value, font: font)
            case .time:
                drawTimeDigits(text.value, points: FIVBScoresheetLayout.headerTimeDigitPoints, font: font)
            case .setStart:
                drawTimePair(text.value, boxes: FIVBScoresheetLayout.setTimePartPoints(set: text.setIndex ?? 1, start: true), font: small)
            case .setEnd:
                drawTimePair(text.value, boxes: FIVBScoresheetLayout.setTimePartPoints(set: text.setIndex ?? 1, start: false), font: small)
            case .matchStart, .matchEnd:
                drawTimePair(text.value, boxes: FIVBScoresheetLayout.matchTimePartPoints(text.anchor), font: font)
            case .matchDuration:
                drawDuration(text.value, font: font)
            case .teamAName:
                drawTeamCode(text.value, at: FIVBScoresheetLayout.headerTeamACodePoints, font: font)
            case .teamBName:
                drawTeamCode(text.value, at: FIVBScoresheetLayout.headerTeamBCodePoints, font: font)
            case .resultsTeamA:
                drawTeamCode(text.value, at: FIVBScoresheetLayout.resultsTeamACodePoints, font: font)
            case .resultsTeamB:
                drawTeamCode(text.value, at: FIVBScoresheetLayout.resultsTeamBCodePoints, font: font)
            case .winnerName:
                drawTeamCode(text.value, at: FIVBScoresheetLayout.winnerCodePoints, font: font)
            default:
                let point = FIVBScoresheetLayout.textPoint(text.anchor, setIndex: text.setIndex)
                let align: Align = [.teamADesignation, .teamBDesignation, .winnerSetsLost, .totalSetDuration].contains(text.anchor) ? .center : .left
                drawText(text.value, at: point, font: font, align: align)
            }
        }

        for (row, player) in sheet.rosterA.enumerated() {
            let p = FIVBScoresheetLayout.rosterPoint(teamA: true, row: row)
            drawText("\(player.jersey)", at: p, font: small, align: .left)
            drawText(player.name, at: CGPoint(x: p.x + 22, y: p.y), font: small, align: .left)
        }
        for (row, player) in sheet.rosterB.enumerated() {
            let p = FIVBScoresheetLayout.rosterPoint(teamA: false, row: row)
            drawText("\(player.jersey)", at: p, font: small, align: .left)
            drawText(player.name, at: CGPoint(x: p.x + 22, y: p.y), font: small, align: .left)
        }
        for (row, jersey) in sheet.liberosA.enumerated() {
            drawText("\(jersey)", at: FIVBScoresheetLayout.liberoPoint(teamA: true, row: row), font: small, align: .left)
        }
        for (row, jersey) in sheet.liberosB.enumerated() {
            drawText("\(jersey)", at: FIVBScoresheetLayout.liberoPoint(teamA: false, row: row), font: small, align: .left)
        }

        for line in sheet.results {
            drawResult(line, total: false)
        }
        drawResult(sheet.totals, total: true)

        for mark in sheet.marks {
            switch mark {
            case .text:
                break
            case let .teamOnSide(set, left, afterChange):
                drawTeamCode(
                    teamName(left, sheet: sheet),
                    at: FIVBScoresheetLayout.teamCodeCharacterPoints(set: set, leftSide: true, afterChange: afterChange),
                    font: small
                )
                drawTeamCode(
                    teamName(left.opponent, sheet: sheet),
                    at: FIVBScoresheetLayout.teamCodeCharacterPoints(set: set, leftSide: false, afterChange: afterChange),
                    font: small
                )
            case let .serveReceive(set, team, serving, afterChange):
                let leftSide = side(set: set, team: team, leftTeamBySet: leftTeamBySet, afterChange: afterChange)
                let p = FIVBScoresheetLayout.serveReceivePoint(set: set, leftSide: leftSide, serving: serving, afterChange: afterChange)
                drawText("X", at: p, font: font, align: .center)
            case let .startingPlayer(set, team, column, jersey, afterChange):
                let leftSide = side(set: set, team: team, leftTeamBySet: leftTeamBySet, afterChange: afterChange)
                drawText("\(jersey)", at: FIVBScoresheetLayout.startingPlayerPoint(set: set, leftSide: leftSide, column: column, afterChange: afterChange), font: font, align: .center)
            case let .substitute(set, team, column, jersey, _, afterChange):
                let leftSide = side(set: set, team: team, leftTeamBySet: leftTeamBySet, afterChange: afterChange)
                drawText("\(jersey)", at: FIVBScoresheetLayout.substitutePoint(set: set, leftSide: leftSide, column: column, returning: false, afterChange: afterChange), font: small, align: .center)
            case let .substituteScore(set, team, column, score, returning, afterChange):
                let leftSide = side(set: set, team: team, leftTeamBySet: leftTeamBySet, afterChange: afterChange)
                drawScorePair(score, boxes: FIVBScoresheetLayout.substituteScorePartPoints(set: set, leftSide: leftSide, column: column, returning: returning, afterChange: afterChange), font: small)
            case let .circleJersey(set, team, column, returning, afterChange):
                let leftSide = side(set: set, team: team, leftTeamBySet: leftTeamBySet, afterChange: afterChange)
                circle(at: FIVBScoresheetLayout.substitutePoint(set: set, leftSide: leftSide, column: column, returning: returning, afterChange: afterChange), radius: 6)
            case let .slashPoint(set, team, point, afterChange):
                let leftSide = side(set: set, team: team, leftTeamBySet: leftTeamBySet, afterChange: afterChange)
                if let p = FIVBScoresheetLayout.pointCenter(set: set, leftSide: leftSide, point: point, afterChange: afterChange) {
                    slash(at: p)
                }
            case let .circlePoint(set, team, point, afterChange):
                let leftSide = side(set: set, team: team, leftTeamBySet: leftTeamBySet, afterChange: afterChange)
                if let p = FIVBScoresheetLayout.pointCenter(set: set, leftSide: leftSide, point: point, afterChange: afterChange) {
                    circle(at: p, radius: 4)
                }
            case let .cancelPoint(set, team, point, afterChange):
                let leftSide = side(set: set, team: team, leftTeamBySet: leftTeamBySet, afterChange: afterChange)
                if let p = FIVBScoresheetLayout.pointCenter(set: set, leftSide: leftSide, point: point, afterChange: afterChange) {
                    cancel(at: p)
                }
            case let .tickService(set, team, column, round, afterChange):
                let leftSide = side(set: set, team: team, leftTeamBySet: leftTeamBySet, afterChange: afterChange)
                if let p = FIVBScoresheetLayout.servicePoint(set: set, leftSide: leftSide, column: column, round: round, afterChange: afterChange) {
                    tick(at: p)
                }
            case let .cancelService(set, team, column, round, afterChange):
                let leftSide = side(set: set, team: team, leftTeamBySet: leftTeamBySet, afterChange: afterChange)
                if let p = FIVBScoresheetLayout.servicePoint(set: set, leftSide: leftSide, column: column, round: round, afterChange: afterChange) {
                    drawText("X", at: p, font: small, align: .center)
                }
            case let .serviceScore(set, team, column, round, score, circled, afterChange):
                let leftSide = side(set: set, team: team, leftTeamBySet: leftTeamBySet, afterChange: afterChange)
                if let p = FIVBScoresheetLayout.serviceScorePoint(set: set, leftSide: leftSide, column: column, round: round, afterChange: afterChange) {
                    drawText("\(score)", at: p, font: UIFont.systemFont(ofSize: 7, weight: .semibold), align: .center)
                    if circled { circle(at: p, radius: 5.2) }
                }
            case let .timeout(set, team, index, score):
                let leftSide = side(set: set, team: team, leftTeamBySet: leftTeamBySet, afterChange: false)
                drawScorePair(score, boxes: FIVBScoresheetLayout.timeoutPartPoints(set: set, leftSide: leftSide, index: index), font: small)
            case let .sanction(row, mark, column, team, set, score):
                drawText(mark, at: FIVBScoresheetLayout.sanctionPoint(row: row, column: column), font: small, align: .center)
                drawText(team == .home ? "A" : "B", at: FIVBScoresheetLayout.sanctionTeamPoint(row: row), font: small, align: .center)
                drawText("\(set)", at: FIVBScoresheetLayout.sanctionSetPoint(row: row), font: small, align: .center)
                drawText(score, at: FIVBScoresheetLayout.sanctionScorePoint(row: row), font: small, align: .center)
            case let .pointsAtChange(points):
                drawText("\(points)", at: FIVBScoresheetLayout.pointsAtChange, font: font, align: .center)
            }
        }
    }

    private static func teamName(_ team: TeamSide, sheet: FIVBScoresheetMarks) -> String {
        if team == .home {
            return sheet.texts.first { $0.anchor == .teamAName }?.value ?? "A"
        }
        return sheet.texts.first { $0.anchor == .teamBName }?.value ?? "B"
    }

    private static func side(set: Int, team: TeamSide, leftTeamBySet: [Int: TeamSide], afterChange: Bool) -> Bool {
        let leftTeam = leftTeamBySet[set] ?? .home
        return FIVBScoresheetLayout.teamIsLeft(set: set, team: team, leftTeam: leftTeam, afterChange: afterChange)
    }

    private static func drawResult(_ line: FIVBSetResultLine, total: Bool) {
        let font = UIFont.systemFont(ofSize: 8, weight: .semibold)
        func put(_ value: Int, _ column: FIVBScoresheetLayout.ResultColumn) {
            let p = total ? FIVBScoresheetLayout.resultTotal(column) : FIVBScoresheetLayout.resultCell(setIndex: line.setIndex, column: column)
            drawText("\(value)", at: p, font: font, align: .center)
        }
        put(line.timeoutsA, .timeoutsA)
        put(line.subsA, .subsA)
        put(line.winsA, .winsA)
        put(line.pointsA, .pointsA)
        put(line.pointsB, .pointsB)
        put(line.winsB, .winsB)
        put(line.subsB, .subsB)
        put(line.timeoutsB, .timeoutsB)
        if let duration = line.durationMinutes {
            if total {
                drawText("\(duration)", at: FIVBScoresheetLayout.textPoint(.totalSetDuration, setIndex: nil), font: font, align: .center)
            } else {
                let p = FIVBScoresheetLayout.resultCell(setIndex: line.setIndex, column: .duration)
                drawText("\(duration)", at: p, font: font, align: .center)
            }
        }
    }

    private static func drawDateDigits(_ value: String, font: UIFont) {
        let parts = value.split(separator: "/").map(String.init)
        let digits: String
        if parts.count == 3 {
            let year = parts[2].filter(\.isNumber)
            let yy = year.count >= 2 ? String(year.suffix(2)) : year.padded(to: 2)
            digits = parts[0].padded(to: 2) + parts[1].padded(to: 2) + yy
        } else {
            let numbers = value.filter(\.isNumber)
            if numbers.count >= 8 {
                digits = String(numbers.prefix(4) + numbers.suffix(2))
            } else {
                digits = String(numbers.suffix(6)).padded(to: 6)
            }
        }
        drawDigits(digits, at: FIVBScoresheetLayout.dateDigitPoints, font: font)
    }

    private static func drawTeamCode(_ value: String, at points: [CGPoint], font: UIFont) {
        let characters = Array(value.uppercased().filter { $0.isLetter || $0.isNumber }.prefix(3))
        for (index, point) in points.enumerated() where index < characters.count {
            drawText(String(characters[index]), at: point, font: font, align: .center)
        }
    }

    private static func drawTimeDigits(_ value: String, points: [CGPoint], font: UIFont) {
        let parts = splitPair(value)
        let digits = parts.0.padded(to: 2) + parts.1.padded(to: 2)
        drawDigits(digits, at: points, font: font)
    }

    private static func drawDigits(_ digits: String, at points: [CGPoint], font: UIFont) {
        for (index, point) in points.enumerated() where index < digits.count {
            let digit = String(digits[digits.index(digits.startIndex, offsetBy: index)])
            drawText(digit, at: point, font: font, align: .center)
        }
    }

    private static func drawTimePair(_ value: String, boxes: (CGPoint, CGPoint), font: UIFont) {
        let parts = splitPair(value)
        drawText(parts.0, at: boxes.0, font: font, align: .center)
        if !parts.1.isEmpty {
            drawText(parts.1, at: boxes.1, font: font, align: .center)
        }
    }

    private static func drawDuration(_ value: String, font: UIFont) {
        let minutes = Int(value) ?? 0
        let boxes = FIVBScoresheetLayout.matchTimePartPoints(.matchDuration)
        drawText("\(minutes / 60)", at: boxes.0, font: font, align: .center)
        drawText(String(format: "%02d", minutes % 60), at: boxes.1, font: font, align: .center)
    }

    private static func drawScorePair(_ value: String, boxes: (CGPoint, CGPoint), font: UIFont) {
        let parts = splitPair(value)
        drawText(parts.0, at: boxes.0, font: font, align: .center)
        if !parts.1.isEmpty {
            drawText(parts.1, at: boxes.1, font: font, align: .center)
        }
    }

    private static func splitPair(_ value: String) -> (String, String) {
        let parts = value.split(separator: ":").map(String.init)
        if parts.count >= 2 { return (parts[0], parts[1]) }
        return (value, "")
    }

    private enum Align { case left, center }

    private static func drawText(_ text: String, at point: CGPoint, font: UIFont, align: Align) {
        let attributes: [NSAttributedString.Key: Any] = [
            .font: font,
            .foregroundColor: UIColor.black
        ]
        let size = (text as NSString).size(withAttributes: attributes)
        var origin = CGPoint(x: point.x, y: point.y - size.height / 2)
        if align == .center { origin.x -= size.width / 2 }
        (text as NSString).draw(at: origin, withAttributes: attributes)
    }

    private static func slash(at point: CGPoint) {
        let path = UIBezierPath()
        path.move(to: CGPoint(x: point.x - 3.2, y: point.y + 3.2))
        path.addLine(to: CGPoint(x: point.x + 3.2, y: point.y - 3.2))
        UIColor.black.setStroke()
        path.lineWidth = 1.0
        path.stroke()
    }

    private static func cancel(at point: CGPoint) {
        let path = UIBezierPath()
        path.move(to: CGPoint(x: point.x - 3.0, y: point.y - 3.0))
        path.addLine(to: CGPoint(x: point.x + 3.0, y: point.y + 3.0))
        path.move(to: CGPoint(x: point.x - 3.0, y: point.y + 3.0))
        path.addLine(to: CGPoint(x: point.x + 3.0, y: point.y - 3.0))
        UIColor.black.setStroke()
        path.lineWidth = 0.7
        path.stroke()
    }

    private static func circle(at point: CGPoint, radius: CGFloat) {
        let rect = CGRect(x: point.x - radius, y: point.y - radius, width: radius * 2, height: radius * 2)
        let path = UIBezierPath(ovalIn: rect)
        UIColor.black.setStroke()
        path.lineWidth = 1
        path.stroke()
    }

    private static func tick(at point: CGPoint) {
        let path = UIBezierPath()
        path.move(to: CGPoint(x: point.x - 2.4, y: point.y + 0.2))
        path.addLine(to: CGPoint(x: point.x - 0.6, y: point.y + 2.4))
        path.addLine(to: CGPoint(x: point.x + 2.8, y: point.y - 2.6))
        UIColor.black.setStroke()
        path.lineWidth = 1.1
        path.stroke()
    }
}

private extension String {
    func padded(to length: Int) -> String {
        if count >= length { return String(suffix(length)) }
        return String(repeating: "0", count: length - count) + self
    }
}
