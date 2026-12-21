import CoreGraphics
import ShankioCore

/// Measured coordinates from the BUCS/FIVB A3 template (PyMuPDF, origin top-left).
enum FIVBScoresheetLayout {
    static let pageSize = CGSize(width: 1190.55, height: 841.89)

    static func textPoint(_ anchor: FIVBAnchor, setIndex: Int?) -> CGPoint {
        switch anchor {
        case .date: return CGPoint(x: 486, y: 65)
        case .time: return CGPoint(x: 628, y: 65)
        case .teamAName: return CGPoint(x: 498, y: 97)
        case .teamBName: return CGPoint(x: 606, y: 97)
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
        let start = startingPlayerPoint(set: set, leftSide: leftSide, column: column, afterChange: afterChange)
        return CGPoint(x: start.x, y: start.y + (returning ? 43.9 : 29.3))
    }

    static func servicePoint(set: Int, leftSide: Bool, column: Int, round: Int, afterChange: Bool) -> CGPoint? {
        let maxRound = set == 5 ? 6 : 8
        guard round >= 1, round <= maxRound else { return nil }
        let roman = romanCenter(set: set, leftSide: leftSide, column: column, afterChange: afterChange)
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
        if set == 5 {
            if afterChange { return CGPoint(x: 748, y: 454) }
            return leftSide ? CGPoint(x: 322, y: 454) : CGPoint(x: 486, y: 454)
        }
        let top = set == 1 || set == 2
        let leftBlock = set == 1 || set == 3
        let y: CGFloat = top ? 126.6 : 289.0
        if leftBlock {
            return leftSide ? CGPoint(x: 309.2, y: y) : CGPoint(x: 486.3, y: y)
        }
        return leftSide ? CGPoint(x: 809.1, y: y) : CGPoint(x: 1090.0, y: y)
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

    static func rosterPoint(teamA: Bool, row: Int) -> CGPoint {
        CGPoint(x: teamA ? 934 : 1048, y: 495.2 + CGFloat(row) * 12.55)
    }

    static func liberoPoint(teamA: Bool, row: Int) -> CGPoint {
        CGPoint(x: teamA ? 934 : 1048, y: 668.5 + CGFloat(row) * 12)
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
