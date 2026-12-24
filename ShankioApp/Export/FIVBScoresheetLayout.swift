import CoreGraphics
import ShankioCore

/// Measured coordinates from the BUCS/FIVB A3 template (PyMuPDF, origin top-left).
enum FIVBScoresheetLayout {
    static let pageSize = CGSize(width: 1190.55, height: 841.89)

    /// Top-left origin crop of one set panel on the A3 sheet.
    /// Matches the SET column through the far POINTS column, including every service round.
    static func confirmationCrop(set index: Int) -> CGRect {
        switch index {
        case 1:
            return CGRect(x: 158, y: 111, width: 506, height: 168)
        case 2:
            return CGRect(x: 658, y: 111, width: 502, height: 168)
        case 3:
            return CGRect(x: 158, y: 274, width: 506, height: 166)
        case 4:
            return CGRect(x: 658, y: 274, width: 502, height: 166)
        default:
            return CGRect(x: 170, y: 436, width: 764, height: 155)
        }
    }

    /// Right-hand TEAMS / LIBERO / OFFICIALS / SIGNATURES panel.
    static let approvalCrop = CGRect(x: 918, y: 436, width: 240, height: 388)

    /// Men checkbox 113.78–129.81 × 95.20–111.23; Women checkbox 176.46–192.49 × 94.90–110.93.
    static let menCategoryPoint = CGPoint(x: 121.80, y: 103.22)
    static let womenCategoryPoint = CGPoint(x: 184.48, y: 102.92)

    static func textPoint(_ anchor: FIVBAnchor, setIndex: Int?) -> CGPoint {
        switch anchor {
        case .date: return CGPoint(x: 486, y: 65)
        case .time: return CGPoint(x: 628, y: 65)
        case .competitionName: return CGPoint(x: 186, y: 43.7)
        case .teamAName: return CGPoint(x: 520.26, y: 97.40)
        case .teamBName: return CGPoint(x: 628.66, y: 97.40)
        case .teamADesignation: return CGPoint(x: 480, y: 97)
        case .teamBDesignation: return CGPoint(x: 670, y: 97)
        case .resultsTeamA: return CGPoint(x: 755, y: 626)
        case .resultsTeamB: return CGPoint(x: 862, y: 626)
        case .winnerName: return CGPoint(x: 808, y: 811)
        case .winnerSetsLost: return CGPoint(x: 892, y: 811)
        case .matchStart: return CGPoint(x: 712, y: 794)
        case .matchEnd: return CGPoint(x: 788, y: 794)
        case .matchDuration: return CGPoint(x: 866, y: 794)
        case .totalSetDuration: return CGPoint(x: 808, y: 771)
        case .setStart:
            return setTimePoint(setIndex ?? 1, start: true)
        case .setEnd:
            return setTimePoint(setIndex ?? 1, start: false)
        case .rosterA, .rosterB:
            return .zero
        }
    }

    static func setTimePoint(_ set: Int, start: Bool) -> CGPoint {
        switch set {
        case 1: return start ? CGPoint(x: 233, y: 125) : CGPoint(x: 590, y: 125)
        case 2: return start ? CGPoint(x: 733, y: 125) : CGPoint(x: 1090, y: 125)
        case 3: return start ? CGPoint(x: 233, y: 287) : CGPoint(x: 590, y: 287)
        case 4: return start ? CGPoint(x: 733, y: 287) : CGPoint(x: 1090, y: 287)
        case 5: return start ? CGPoint(x: 246, y: 451) : CGPoint(x: 590, y: 451)
        default: return CGPoint(x: 233, y: 125)
        }
    }

    /// One point per digit: DD, MM, YY. The year uses the last two digits.
    static var dateDigitPoints: [CGPoint] {
        [
            CGPoint(x: 490.16, y: 65.04), CGPoint(x: 506.19, y: 65.04),
            CGPoint(x: 522.22, y: 65.04), CGPoint(x: 538.23, y: 65.04),
            CGPoint(x: 554.25, y: 65.04), CGPoint(x: 570.30, y: 65.04)
        ]
    }

    static var headerTeamACodePoints: [CGPoint] {
        threeCharacterPoints(box: (496.21, 89.39, 544.31, 105.41), ticks: (512.23, 528.26))
    }

    static var headerTeamBCodePoints: [CGPoint] {
        threeCharacterPoints(box: (604.61, 89.39, 652.71, 105.41), ticks: (620.63, 636.66))
    }

    static var resultsTeamACodePoints: [CGPoint] {
        threeCharacterPoints(box: (731.17, 618.08, 779.27, 634.11), ticks: (747.19, 763.22))
    }

    static var resultsTeamBCodePoints: [CGPoint] {
        threeCharacterPoints(box: (837.69, 618.08, 885.78, 634.11), ticks: (853.71, 869.73))
    }

    static var winnerCodePoints: [CGPoint] {
        threeCharacterPoints(box: (784.52, 802.94, 832.62, 818.96), ticks: (800.54, 816.57))
    }

    /// One point per digit: HH and mm. The colon is printed on the sheet.
    static var headerTimeDigitPoints: [CGPoint] {
        [
            CGPoint(x: 632.09, y: 65.04), CGPoint(x: 647.83, y: 65.04),
            CGPoint(x: 663.86, y: 65.04), CGPoint(x: 680.18, y: 65.04)
        ]
    }

    static func setTimePartPoints(set: Int, start: Bool) -> (CGPoint, CGPoint) {
        let box: (CGFloat, CGFloat, CGFloat, CGFloat)
        switch (set, start) {
        case (1, true), (3, true):
            box = (218.16, set == 1 ? 118.14 : 280.51, 247.55, set == 1 ? 131.50 : 293.87)
        case (1, false), (3, false):
            box = (574.00, set == 1 ? 118.14 : 280.51, 606.06, set == 1 ? 131.50 : 293.87)
        case (2, true), (4, true):
            box = (718.01, set == 2 ? 118.14 : 280.51, 747.40, set == 2 ? 131.50 : 293.87)
        case (2, false), (4, false):
            box = (1073.84, set == 2 ? 118.14 : 280.51, 1105.90, set == 2 ? 131.50 : 293.87)
        case (5, true):
            box = (230.89, 444.73, 260.29, 458.09)
        case (5, false):
            box = (574.00, 444.45, 606.06, 457.81)
        default:
            box = (218.16, 118.14, 247.55, 131.50)
        }
        let colonX: CGFloat
        switch (set, start) {
        case (1, true), (3, true): colonX = 232.39
        case (1, false), (3, false), (5, false): colonX = 589.52
        case (2, true), (4, true): colonX = 732.24
        case (2, false), (4, false): colonX = 1089.36
        case (5, true): colonX = 245.12
        default: colonX = 232.39
        }
        let y = (box.1 + box.3) / 2
        return (
            CGPoint(x: (box.0 + colonX) / 2, y: y),
            CGPoint(x: (colonX + box.2) / 2, y: y)
        )
    }

    static func matchTimePartPoints(_ anchor: FIVBAnchor) -> (CGPoint, CGPoint) {
        switch anchor {
        case .matchStart:
            return (CGPoint(x: 712.65, y: 793.4), CGPoint(x: 737.28, y: 793.4))
        case .matchEnd:
            return (CGPoint(x: 788.49, y: 793.0), CGPoint(x: 813.12, y: 793.0))
        case .matchDuration:
            return (CGPoint(x: 866.26, y: 792.5), CGPoint(x: 890.89, y: 792.5))
        default:
            return (CGPoint(x: 712.65, y: 793.4), CGPoint(x: 737.28, y: 793.4))
        }
    }

    static func teamIsLeft(set: Int, team: TeamSide, leftTeam: TeamSide, afterChange: Bool) -> Bool {
        if set == 5 && afterChange {
            return false
        }
        return team == leftTeam
    }

    static func romanCenter(set: Int, leftSide: Bool, column: Int, afterChange: Bool) -> CGPoint {
        let origin = romanOrigin(set: set, leftSide: leftSide, afterChange: afterChange)
        let step: CGFloat = set == 5 ? 31.5 : 31.4
        return CGPoint(x: origin.x + CGFloat(column) * step, y: origin.y)
    }

    static func startingPlayerPoint(set: Int, leftSide: Bool, column: Int, afterChange: Bool) -> CGPoint {
        let roman = romanCenter(set: set, leftSide: leftSide, column: column, afterChange: afterChange)
        return CGPoint(x: roman.x, y: roman.y + 18.1)
    }

    static func substitutePoint(set: Int, leftSide: Bool, column: Int, returning: Bool, afterChange: Bool) -> CGPoint {
        let start = startingPlayerPoint(set: set, leftSide: leftSide, column: column, afterChange: afterChange)
        return CGPoint(x: start.x, y: start.y + 14.6)
    }

    static func substituteScorePoint(set: Int, leftSide: Bool, column: Int, returning: Bool, afterChange: Bool) -> CGPoint {
        let boxes = substituteScorePartPoints(set: set, leftSide: leftSide, column: column, returning: returning, afterChange: afterChange)
        return CGPoint(x: (boxes.0.x + boxes.1.x) / 2, y: boxes.0.y)
    }

    /// Left and right score boxes. The colon is printed in the cell.
    static func substituteScorePartPoints(set: Int, leftSide: Bool, column: Int, returning: Bool, afterChange: Bool) -> (CGPoint, CGPoint) {
        let roman = romanCenter(set: set, leftSide: leftSide, column: column, afterChange: afterChange)
        let y: CGFloat
        if set == 5 {
            y = returning ? 534.55 : 520.12
        } else {
            let first: CGFloat = (set == 1 || set == 2) ? 193.49 : 355.86
            y = returning ? first + 14.36 : first
        }
        return (CGPoint(x: roman.x - 7.6, y: y), CGPoint(x: roman.x + 8.0, y: y))
    }

    static func servicePoint(set: Int, leftSide: Bool, column: Int, round: Int, afterChange: Bool) -> CGPoint? {
        let maxRound = set == 5 ? 6 : 8
        guard round >= 1, round <= maxRound else { return nil }
        let box = round - 1
        let rows = set == 5 ? 3 : 4
        let subCol = box / rows
        let subRow = box % rows
        let first = serviceFirstBox(set: set, leftSide: leftSide, afterChange: afterChange)
        let xStep: CGFloat = set == 5 ? 14.7 : 15.55
        let yStep: CGFloat = set == 5 ? 14.8 : 14.66
        return CGPoint(
            x: first.x + CGFloat(column) * (set == 5 ? 31.5 : 31.4) + CGFloat(subCol) * xStep,
            y: first.y + CGFloat(subRow) * yStep
        )
    }

    /// Full service box. The printed round number sits in the top-right corner.
    static func serviceBoxRect(set: Int, leftSide: Bool, column: Int, round: Int, afterChange: Bool) -> CGRect? {
        let maxRound = set == 5 ? 6 : 8
        guard round >= 1, round <= maxRound else { return nil }
        let roman = romanOrigin(set: set, leftSide: leftSide, afterChange: afterChange)
        let box = round - 1
        let rows = set == 5 ? 3 : 4
        let subCol = box / rows
        let subRow = box % rows
        let xStep: CGFloat = set == 5 ? 15.3 : 15.55
        let yStep: CGFloat = set == 5 ? 14.8 : 14.66
        let columnStep: CGFloat = set == 5 ? 31.5 : 31.4
        let right = roman.x + CGFloat(column) * columnStep + CGFloat(subCol) * xStep
        let top: CGFloat
        if set == 5 {
            top = 544.0 + CGFloat(subRow) * yStep
        } else {
            top = ((set == 1 || set == 2) ? 217.0 : 379.4) + CGFloat(subRow) * yStep
        }
        return CGRect(x: right - xStep, y: top, width: xStep, height: yStep)
    }

    /// Empty body of the service box. The printed round number sits in the top-right corner.
    static func serviceScorePoint(set: Int, leftSide: Bool, column: Int, round: Int, afterChange: Bool) -> CGPoint? {
        guard let number = servicePoint(set: set, leftSide: leftSide, column: column, round: round, afterChange: afterChange) else {
            return nil
        }
        return CGPoint(x: number.x - 5.4, y: number.y + 4.2)
    }

    static func pointCenter(set: Int, leftSide: Bool, point: Int, afterChange: Bool) -> CGPoint? {
        if set == 5 {
            if afterChange {
                return set5GridPoint(point: point, columns: [881.41, 896.44, 912.38], originY: 469.63, rows: 10, maxPoint: 30)
            }
            if leftSide {
                guard (1...8).contains(point) else { return nil }
                return CGPoint(x: 403.45, y: 470.01 + CGFloat(point - 1) * 9.43)
            }
            return set5GridPoint(point: point, columns: [616.08, 631.11, 647.06], originY: 469.68, rows: 10, maxPoint: 30)
        }
        guard (1...48).contains(point) else { return nil }
        let origin = pointsOrigin(set: set, leftSide: leftSide)
        let columns = pointsColumns(set: set, leftSide: leftSide)
        let col = (point - 1) / 12
        let row = (point - 1) % 12
        return CGPoint(x: columns[col], y: origin.y + CGFloat(row) * 7.539)
    }

    static func pointsColumnIndex(set: Int, point: Int, leftSide: Bool, afterChange: Bool) -> Int {
        if set == 5 {
            if afterChange || !leftSide {
                return max(0, (point - 1) / 10)
            }
            return 0
        }
        return max(0, (point - 1) / 12)
    }

    static func timeoutPoint(set: Int, leftSide: Bool, index: Int) -> CGPoint {
        let x: CGFloat
        let y0: CGFloat
        if set == 5 {
            y0 = 564.88
            if leftSide {
                x = 404.25
            } else {
                x = 630.80
            }
        } else {
            y0 = set == 1 || set == 2 ? 251.16 : 413.53
            let leftBlock = set == 1 || set == 3
            if leftBlock {
                x = leftSide ? 397.09 : 631.30
            } else {
                x = leftSide ? 896.93 : 1131.30
            }
        }
        return CGPoint(x: x, y: y0 + CGFloat(index) * 15.43)
    }

    /// Left and right timeout score boxes. The colon is printed in the cell.
    static func timeoutPartPoints(set: Int, leftSide: Bool, index: Int) -> (CGPoint, CGPoint) {
        let colon = timeoutPoint(set: set, leftSide: leftSide, index: index)
        return (CGPoint(x: colon.x - 11.2, y: colon.y), CGPoint(x: colon.x + 12.0, y: colon.y))
    }

    static func serveReceivePoint(set: Int, leftSide: Bool, serving: Bool, afterChange: Bool) -> CGPoint {
        if set == 5 {
            if afterChange {
                return CGPoint(x: serving ? 867.3 : 867.5, y: serving ? 448.4 : 458.8)
            }
            if leftSide {
                return CGPoint(x: serving ? 380.07 : 380.35, y: serving ? 448.44 : 458.81)
            }
            return CGPoint(x: serving ? 427.84 : 428.12, y: serving ? 448.44 : 458.81)
        }
        let top = set == 1 || set == 2
        let leftBlock = set == 1 || set == 3
        let yS: CGFloat = top ? 121.96 : 284.33
        let yR: CGFloat = top ? 132.34 : 294.71
        let y = serving ? yS : yR
        if leftBlock {
            return CGPoint(x: leftSide ? 367.41 : 428.07, y: y)
        }
        return CGPoint(x: leftSide ? 867.25 : 927.92, y: y)
    }

    static func teamNamePoint(set: Int, leftSide: Bool, afterChange: Bool) -> CGPoint {
        let points = teamCodeCharacterPoints(set: set, leftSide: leftSide, afterChange: afterChange)
        return points[points.count / 2]
    }

    static func teamCodeCharacterPoints(set: Int, leftSide: Bool, afterChange: Bool) -> [CGPoint] {
        if set == 5 {
            if afterChange {
                return leftSide
                    ? threeCharacterPoints(box: (966.01, 444.64, 1014.10, 460.67), ticks: (982.03, 998.05))
                    : threeCharacterPoints(box: (1062.39, 444.64, 1110.48, 460.67), ticks: (1078.41, 1094.43))
            }
            return leftSide
                ? threeCharacterPoints(box: (297.70, 445.59, 345.79, 461.61), ticks: (313.72, 329.75))
                : threeCharacterPoints(box: (462.28, 445.20, 510.37, 461.22), ticks: (478.30, 494.32))
        }
        let top = set == 1 || set == 2
        let leftBlock = set == 1 || set == 3
        let y0: CGFloat = top ? 118.58 : 280.95
        let y1: CGFloat = top ? 134.61 : 296.98
        if leftBlock {
            return leftSide
                ? threeCharacterPoints(box: (285.12, y0, 333.21, y1), ticks: (301.14, 317.16))
                : threeCharacterPoints(box: (462.28, y0, 510.37, y1), ticks: (478.30, 494.32))
        }
        return leftSide
            ? threeCharacterPoints(box: (784.96, y0, 833.06, y1), ticks: (800.98, 817.01))
            : threeCharacterPoints(box: (962.12, y0, 1010.22, y1), ticks: (978.14, 994.17))
    }

    private static func threeCharacterPoints(
        box: (CGFloat, CGFloat, CGFloat, CGFloat),
        ticks: (CGFloat, CGFloat)
    ) -> [CGPoint] {
        let y = (box.1 + box.3) / 2
        return [
            CGPoint(x: (box.0 + ticks.0) / 2, y: y),
            CGPoint(x: (ticks.0 + ticks.1) / 2, y: y),
            CGPoint(x: (ticks.1 + box.2) / 2, y: y)
        ]
    }

    static func sanctionPoint(row: Int, column: FIVBSanctionColumn) -> CGPoint {
        let y = 654.23 + CGFloat(row) * 11.92
        switch column {
        case .warning: return CGPoint(x: 45.19, y: y)
        case .penalty: return CGPoint(x: 69.85, y: y)
        case .expulsion: return CGPoint(x: 95.35, y: y)
        case .disqualification: return CGPoint(x: 120.19, y: y)
        }
    }

    static func sanctionTeamPoint(row: Int) -> CGPoint { CGPoint(x: 139.6, y: 654.23 + CGFloat(row) * 11.92) }
    static func sanctionSetPoint(row: Int) -> CGPoint { CGPoint(x: 160.0, y: 654.23 + CGFloat(row) * 11.92) }
    static func sanctionScorePoint(row: Int) -> CGPoint { CGPoint(x: 195.2, y: 654.23 + CGFloat(row) * 11.92) }

    static func resultCell(setIndex: Int, column: ResultColumn) -> CGPoint {
        let ys: [CGFloat] = [667.24, 687.66, 707.71, 728.14, 748.24]
        let y = ys[max(0, min(setIndex - 1, 4))]
        return CGPoint(x: column.x, y: y)
    }

    static func resultTotal(_ column: ResultColumn) -> CGPoint {
        CGPoint(x: column.x, y: 768.5)
    }

    /// Centres of the printed N° boxes. Team A 927.00–940.50, Team B 1040.50–1055.00.
    static func rosterJerseyPoint(teamA: Bool, row: Int) -> CGPoint {
        CGPoint(x: teamA ? 933.75 : 1047.75, y: rosterRowCenter(row))
    }

    static func rosterNamePoint(teamA: Bool, row: Int) -> CGPoint {
        CGPoint(x: teamA ? 943.5 : 1057.5, y: rosterRowCenter(row))
    }

    static func rosterPoint(teamA: Bool, row: Int) -> CGPoint {
        rosterJerseyPoint(teamA: teamA, row: row)
    }

    static func liberoJerseyPoint(teamA: Bool, row: Int) -> CGPoint {
        CGPoint(x: teamA ? 933.75 : 1047.75, y: 668.0 + CGFloat(row) * 11.25)
    }

    static func liberoNamePoint(teamA: Bool, row: Int) -> CGPoint {
        CGPoint(x: teamA ? 943.5 : 1057.5, y: 668.0 + CGFloat(row) * 11.25)
    }

    static func liberoPoint(teamA: Bool, row: Int) -> CGPoint {
        liberoJerseyPoint(teamA: teamA, row: row)
    }

    static func rosterTeamCodePoints(teamA: Bool) -> [CGPoint] {
        teamA
            ? threeCharacterPoints(box: (966.0, 444.5, 1014.0, 460.5), ticks: (982.0, 998.0))
            : threeCharacterPoints(box: (1062.5, 444.5, 1110.0, 460.5), ticks: (1078.0, 1094.0))
    }

    /// Printed A/B circles in the TEAMS roster header.
    /// Left circle 932.90–953.82, right circle 1127.78–1148.70, both y 443.24–464.43.
    static func rosterDesignationPoint(teamA: Bool) -> CGPoint {
        CGPoint(x: teamA ? 943.36 : 1138.24, y: 453.83)
    }

    private static func rosterRowCenter(_ row: Int) -> CGFloat {
        let centers: [CGFloat] = [
            482.25, 495.00, 507.75, 520.25, 532.75, 545.25,
            557.25, 569.25, 582.00, 594.75, 607.50, 620.25,
            632.93, 645.62
        ]
        return centers[max(0, min(row, centers.count - 1))]
    }

    /// OFFICIALS rows: C 695.78–707.80, AC1 707.80–719.47, AC2 719.47–731.14, T 731.14–743.16, M 743.16–755.19.
    static func officialNamePoint(teamA: Bool, row: Int) -> CGPoint {
        let ys: [CGFloat] = [701.79, 713.64, 725.31, 737.15, 749.18]
        let y = ys[max(0, min(row, ys.count - 1))]
        return CGPoint(x: teamA ? 932 : 1056, y: y)
    }

    /// Captain box 765.78–793.17; coach box 793.17–820.96. Signatures sit to the right of the printed labels.
    static func captainSignatureRect(teamA: Bool) -> CGRect {
        CGRect(x: teamA ? 982 : 1096, y: 768.4, width: 54, height: 22.4)
    }

    static func coachSignatureRect(teamA: Bool) -> CGRect {
        CGRect(x: teamA ? 982 : 1096, y: 796.0, width: 54, height: 22.4)
    }

    /// APPROVAL name rows: 1st 708.39–724.42, 2nd 724.42–740.46, Scorer 740.46–756.49, Assistant 756.49–772.52.
    static func approvalOfficialPoint(_ row: Int) -> CGPoint {
        let ys: [CGFloat] = [716.41, 732.44, 748.48, 764.51]
        return CGPoint(x: 268, y: ys[max(0, min(row, ys.count - 1))])
    }

    static func approvalOfficialSignatureRect(_ row: Int) -> CGRect {
        let tops: [CGFloat] = [709.4, 725.4, 741.5, 757.5]
        let y = tops[max(0, min(row, tops.count - 1))]
        return CGRect(x: 534, y: y, width: 150, height: 14)
    }

    /// Line-judge rows: 1/2 at 772.52–788.55, 3/4 at 788.55–804.58.
    static func approvalLineJudgePoint(_ index: Int) -> CGPoint {
        let left = index == 0 || index == 2
        let top = index < 2
        return CGPoint(x: left ? 232 : 492, y: top ? 780.54 : 796.57)
    }

    /// Seven REMARKS rows. The first two sit beside the printed REMARKS label.
    static var remarksLineRects: [CGRect] {
        [
            CGRect(x: 310, y: 593.9, width: 374, height: 9.8),
            CGRect(x: 310, y: 604.6, width: 374, height: 9.8),
            CGRect(x: 232, y: 615.3, width: 452, height: 9.8),
            CGRect(x: 232, y: 626.0, width: 452, height: 9.8),
            CGRect(x: 232, y: 636.7, width: 452, height: 9.8),
            CGRect(x: 232, y: 647.4, width: 452, height: 9.8),
            CGRect(x: 232, y: 658.1, width: 452, height: 9.8)
        ]
    }

    static let pointsAtChange = CGPoint(x: 849, y: 453.6)

    private static func romanOrigin(set: Int, leftSide: Bool, afterChange: Bool) -> CGPoint {
        if set == 5 {
            if afterChange { return CGPoint(x: 701.61, y: 474.43) }
            return leftSide ? CGPoint(x: 215.36, y: 474.43) : CGPoint(x: 437.40, y: 474.43)
        }
        let top = set == 1 || set == 2
        let leftBlock = set == 1 || set == 3
        let y: CGFloat = top ? 148.04 : 310.41
        if leftBlock {
            return leftSide ? CGPoint(x: 202.01, y: y) : CGPoint(x: 436.20, y: y)
        }
        return leftSide ? CGPoint(x: 701.86, y: y) : CGPoint(x: 936.04, y: y)
    }

    private static func serviceFirstBox(set: Int, leftSide: Bool, afterChange: Bool) -> CGPoint {
        let roman = romanOrigin(set: set, leftSide: leftSide, afterChange: afterChange)
        if set == 5 {
            return CGPoint(x: roman.x - 1.65, y: 547.18)
        }
        let y: CGFloat = (set == 1 || set == 2) ? 220.42 : 382.79
        return CGPoint(x: roman.x - 2.57, y: y)
    }

    private static func pointsOrigin(set: Int, leftSide: Bool) -> CGPoint {
        let y: CGFloat = (set == 1 || set == 2) ? 143.00 : 305.37
        return CGPoint(x: pointsColumns(set: set, leftSide: leftSide)[0], y: y)
    }

    private static func pointsColumns(set: Int, leftSide: Bool) -> [CGFloat] {
        let leftBlock = set == 1 || set == 3
        if leftBlock {
            return leftSide
                ? [381.70, 391.42, 402.66, 414.13]
                : [616.45, 626.17, 637.41, 648.89]
        }
        return leftSide
            ? [881.55, 891.27, 902.51, 913.98]
            : [1116.30, 1126.01, 1137.26, 1148.73]
    }

    private static func set5GridPoint(point: Int, columns: [CGFloat], originY: CGFloat, rows: Int, maxPoint: Int) -> CGPoint? {
        guard (1...maxPoint).contains(point) else { return nil }
        let col = (point - 1) / rows
        let row = (point - 1) % rows
        return CGPoint(x: columns[col], y: originY + CGFloat(row) * 7.54)
    }

    enum ResultColumn {
        case timeoutsA, subsA, winsA, pointsA, duration, pointsB, winsB, subsB, timeoutsB
        var x: CGFloat {
            switch self {
            case .timeoutsA: return 707.54
            case .subsA: return 725.51
            case .winsA: return 744.43
            case .pointsA: return 765.01
            case .duration: return 818.4
            case .pointsB: return 852.34
            case .winsB: return 872.91
            case .subsB: return 891.03
            case .timeoutsB: return 909.86
            }
        }
    }
}
