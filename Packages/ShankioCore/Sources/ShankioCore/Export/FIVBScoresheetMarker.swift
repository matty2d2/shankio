import Foundation

/// Marks produced by applying FIVB scoresheet instructions (page 2) to the event log.
public enum FIVBMark: Equatable, Sendable {
    case text(String, FIVBAnchor)
    case slashPoint(set: Int, team: TeamSide, point: Int, afterChange: Bool)
    case circlePoint(set: Int, team: TeamSide, point: Int, afterChange: Bool)
    case cancelPoint(set: Int, team: TeamSide, point: Int, afterChange: Bool)
    case startingPlayer(set: Int, team: TeamSide, column: Int, jersey: Int, afterChange: Bool)
    case substitute(set: Int, team: TeamSide, column: Int, jersey: Int, returning: Bool, afterChange: Bool)
    case substituteScore(set: Int, team: TeamSide, column: Int, score: String, returning: Bool, afterChange: Bool)
    case circleJersey(set: Int, team: TeamSide, column: Int, returning: Bool, afterChange: Bool)
    case tickService(set: Int, team: TeamSide, column: Int, round: Int, afterChange: Bool)
    case cancelService(set: Int, team: TeamSide, column: Int, round: Int, afterChange: Bool)
    case serviceScore(set: Int, team: TeamSide, column: Int, round: Int, score: Int, circled: Bool, afterChange: Bool)
    case timeout(set: Int, team: TeamSide, index: Int, score: String)
    case serveReceive(set: Int, team: TeamSide, serving: Bool, afterChange: Bool)
    case teamOnSide(set: Int, left: TeamSide, afterChange: Bool)
    case sanction(row: Int, mark: String, column: FIVBSanctionColumn, team: TeamSide, set: Int, score: String)
    case pointsAtChange(Int)
}

public enum FIVBSanctionColumn: String, Sendable {
    case warning, penalty, expulsion, disqualification
}

public enum FIVBAnchor: String, Sendable {
    case date, time, competitionName, teamAName, teamBName, teamADesignation, teamBDesignation
    case rosterA, rosterB
    case resultsTeamA, resultsTeamB
    case winnerName, winnerSetsLost
    case matchStart, matchEnd, matchDuration, totalSetDuration
    case setStart, setEnd
}

public struct FIVBAnchoredText: Equatable, Sendable {
    public var anchor: FIVBAnchor
    public var value: String
    public var setIndex: Int?
}

public struct FIVBRosterEntry: Equatable, Sendable {
    public var jersey: Int
    public var name: String
}

public struct FIVBScoresheetMarks: Equatable, Sendable {
    public var marks: [FIVBMark]
    public var texts: [FIVBAnchoredText]
    public var rosterA: [FIVBRosterEntry]
    public var rosterB: [FIVBRosterEntry]
    public var liberosA: [FIVBRosterEntry]
    public var liberosB: [FIVBRosterEntry]
    public var captainA: Int?
    public var captainB: Int?
    public var staffA: TeamStaff
    public var staffB: TeamStaff
    public var officials: MatchOfficials
    public var remarks: String
    public var competitionName: String
    public var category: MatchCategory?
    public var results: [FIVBSetResultLine]
    public var totals: FIVBSetResultLine
    public var homeCode: String
    public var awayCode: String
    public var teamASide: TeamSide
    public var sidesDecided: Bool

    public func code(for side: TeamSide) -> String {
        side == .home ? homeCode : awayCode
    }

    public func designation(for side: TeamSide) -> String {
        side == teamASide ? "A" : "B"
    }
}

public struct FIVBSetResultLine: Equatable, Sendable {
    public var setIndex: Int
    public var timeoutsA: Int
    public var timeoutsB: Int
    public var subsA: Int
    public var subsB: Int
    public var winsA: Int
    public var winsB: Int
    public var pointsA: Int
    public var pointsB: Int
    public var durationMinutes: Int?
}

public enum FIVBScoresheetMarker {
    public static func marks(from csv: String) throws -> FIVBScoresheetMarks {
        let log = try FIVBEventLogCSV.parse(csv)
        return marks(config: log.config, events: log.events)
    }

    public static func competitionLine(config: MatchConfig) -> String {
        let competition = config.competitionName.trimmingCharacters(in: .whitespacesAndNewlines)
        let home = config.home.name.trimmingCharacters(in: .whitespacesAndNewlines)
        let away = config.away.name.trimmingCharacters(in: .whitespacesAndNewlines)
        let matchup: String
        if !home.isEmpty && !away.isEmpty {
            matchup = "\(home) vs \(away)"
        } else if !home.isEmpty {
            matchup = home
        } else {
            matchup = away
        }
        if competition.isEmpty { return matchup }
        if matchup.isEmpty { return competition }
        return "\(competition) \(matchup)"
    }

    public static func marks(config: MatchConfig, events: [MatchEvent]) -> FIVBScoresheetMarks {
        var builder = MarkerState(config: config, teamASide: config.resolvedTeamASide(from: events))
        var prefix: [MatchEvent] = []
        for event in events {
            prefix.append(event)
            let session = MatchSession(config: config, events: prefix)
            builder.apply(event: event, session: session)
        }
        return builder.finish()
    }
}

private struct MarkerState {
    let config: MatchConfig
    let teamASide: TeamSide
    var marks: [FIVBMark] = []
    var texts: [FIVBAnchoredText] = []
    var results: [FIVBSetResultLine] = []
    var setState: SetMarkState?
    var matchStart: Date?
    var matchEnd: Date?
    var totalSetMinutes = 0

    var teamBSide: TeamSide { teamASide.opponent }

    init(config: MatchConfig, teamASide: TeamSide) {
        self.config = config
        self.teamASide = teamASide
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_GB")
        formatter.dateFormat = "dd/MM/yy"
        texts.append(FIVBAnchoredText(anchor: .date, value: formatter.string(from: config.createdAt), setIndex: nil))
        formatter.dateFormat = "HH:mm"
        texts.append(FIVBAnchoredText(anchor: .time, value: formatter.string(from: config.createdAt), setIndex: nil))
        let competition = FIVBScoresheetMarker.competitionLine(config: config)
        if !competition.isEmpty {
            texts.append(FIVBAnchoredText(anchor: .competitionName, value: competition, setIndex: nil))
        }
        let teamA = config.team(teamASide)
        let teamB = config.team(teamBSide)
        texts.append(FIVBAnchoredText(anchor: .teamAName, value: teamA.scoresheetCode, setIndex: nil))
        texts.append(FIVBAnchoredText(anchor: .teamBName, value: teamB.scoresheetCode, setIndex: nil))
        texts.append(FIVBAnchoredText(anchor: .resultsTeamA, value: teamA.scoresheetCode, setIndex: nil))
        texts.append(FIVBAnchoredText(anchor: .resultsTeamB, value: teamB.scoresheetCode, setIndex: nil))
    }

    mutating func apply(event: MatchEvent, session: MatchSession) {
        switch event.payload {
        case .matchConfigured:
            break
        case let .setStarted(index, lineupHome, lineupAway, firstServer, homeCourtSide):
            startSet(
                index: index,
                lineupHome: lineupHome,
                lineupAway: lineupAway,
                firstServer: firstServer,
                homeOnLeft: homeCourtSide == .left,
                timestamp: event.timestamp
            )
        case let .rallyWon(team, _, wasSideOut, homeScore, awayScore, sideOutScore):
            recordPoint(
                winner: team,
                circled: false,
                wasSideOut: wasSideOut,
                homeScore: homeScore,
                awayScore: awayScore,
                sideOutScore: sideOutScore,
                session: session
            )
        case let .sanction(team, card, target, awarded, homeScore, awayScore, sideOutScore):
            recordSanction(team: team, card: card, target: target, session: session)
            if card == .red, let awarded {
                recordPoint(
                    winner: awarded,
                    circled: true,
                    wasSideOut: sideOutScore != nil || awarded != (setState?.serving ?? awarded),
                    homeScore: homeScore,
                    awayScore: awayScore,
                    sideOutScore: sideOutScore,
                    session: session
                )
            }
        case let .timeout(team, requesting, opponent):
            recordTimeout(team: team, requesting: requesting, opponent: opponent)
        case let .substitution(team, playerOut, playerIn, slotIndex, _):
            recordSubstitution(team: team, playerOut: playerOut, playerIn: playerIn, slot: slotIndex, session: session)
        case .liberoReplace:
            break
        case .sideChangeAcknowledged(let reason) where reason == .indoorDecidingEight:
            applyCourtChange(session: session)
        case let .setCompleted(winner, home, away):
            finishSet(winner: winner, home: home, away: away, timestamp: event.timestamp, session: session)
        case let .matchCompleted(winner):
            finishMatch(winner: winner, session: session)
        default:
            break
        }
    }

    mutating func startSet(
        index: Int,
        lineupHome: RotationLineup,
        lineupAway: RotationLineup,
        firstServer: TeamSide,
        homeOnLeft: Bool,
        timestamp: Date
    ) {
        if matchStart == nil { matchStart = timestamp }
        let left: TeamSide = homeOnLeft ? .home : .away
        marks.append(.teamOnSide(set: index, left: left, afterChange: false))
        marks.append(.serveReceive(set: index, team: firstServer, serving: true, afterChange: false))
        marks.append(.serveReceive(set: index, team: firstServer.opponent, serving: false, afterChange: false))

        // 3.1 start time is recorded when the set begins.
        texts.append(FIVBAnchoredText(anchor: .setStart, value: timeString(timestamp), setIndex: index))
        if index == 1 {
            texts.append(FIVBAnchoredText(anchor: .teamADesignation, value: "A", setIndex: nil))
            texts.append(FIVBAnchoredText(anchor: .teamBDesignation, value: "B", setIndex: nil))
        }

        var state = SetMarkState(index: index, serving: firstServer, homeOnLeft: homeOnLeft)
        for column in 0..<6 {
            let homeJersey = config.home.player(id: lineupHome.slots[column])?.jerseyNumber ?? 0
            let awayJersey = config.away.player(id: lineupAway.slots[column])?.jerseyNumber ?? 0
            marks.append(.startingPlayer(set: index, team: .home, column: column, jersey: homeJersey, afterChange: false))
            marks.append(.startingPlayer(set: index, team: .away, column: column, jersey: awayJersey, afterChange: false))
            state.starters[.home, default: [:]][column] = homeJersey
            state.starters[.away, default: [:]][column] = awayJersey
        }

        // 3.3.a first service is ticked in box 1 of the serving player's column (I).
        marks.append(.tickService(set: index, team: firstServer, column: 0, round: 1, afterChange: false))
        var first = ServiceTrack(column: 0, round: 1, ticked: true, hasServed: true, afterChange: false)
        first.nextRound[0] = 2
        state.service[firstServer] = first
        state.service[firstServer.opponent] = ServiceTrack(column: 0, round: 1, ticked: false, hasServed: false, afterChange: false)
        setState = state
    }

    mutating func recordPoint(
        winner: TeamSide,
        circled: Bool,
        wasSideOut: Bool,
        homeScore: Int,
        awayScore: Int,
        sideOutScore: Int?,
        session: MatchSession
    ) {
        guard var state = setState else { return }
        guard let set = session.state.sets.last(where: { $0.index == state.index }) else { return }
        let point: Int
        if homeScore > 0 || awayScore > 0 {
            point = winner == .home ? homeScore : awayScore
        } else {
            point = set.score(for: winner)
        }
        let afterChange = panelAfterChange(state: state, team: winner)
        if circled {
            marks.append(.circlePoint(set: state.index, team: winner, point: point, afterChange: afterChange))
        } else {
            marks.append(.slashPoint(set: state.index, team: winner, point: point, afterChange: afterChange))
        }
        state.pointsScored[winner, default: 0] = point

        let lostServe = wasSideOut || winner != state.serving
        if !lostServe {
            setState = state
            return
        }

        // 3.3.a / 3.3.c: serving team lost the rally; write the side-out score in the service box.
        let servingScore: Int
        if let sideOutScore {
            servingScore = sideOutScore
        } else if homeScore > 0 || awayScore > 0 {
            servingScore = state.serving == .home ? homeScore : awayScore
        } else {
            servingScore = set.score(for: state.serving)
        }
        if let track = state.service[state.serving] {
            marks.append(.serviceScore(
                set: state.index,
                team: state.serving,
                column: track.column,
                round: track.round,
                score: servingScore,
                circled: false,
                afterChange: track.afterChange
            ))
        }

        // 3.3.b opponent gains serve and rotates.
        var incoming = state.service[winner] ?? ServiceTrack(column: 0, round: 1, ticked: false, hasServed: false, afterChange: false)
        let incomingPanel = panelAfterChange(state: state, team: winner)
        if !incoming.hasServed {
            marks.append(.cancelService(set: state.index, team: winner, column: 0, round: 1, afterChange: incomingPanel))
            incoming.column = 1
            incoming.round = 1
            incoming.nextRound[1] = 2
        } else {
            incoming.column = (incoming.column + 1) % 6
            incoming.round = incoming.nextRound[incoming.column, default: 1]
            incoming.nextRound[incoming.column] = incoming.round + 1
        }
        marks.append(.tickService(
            set: state.index,
            team: winner,
            column: incoming.column,
            round: incoming.round,
            afterChange: incomingPanel
        ))
        incoming.ticked = true
        incoming.hasServed = true
        incoming.afterChange = incomingPanel
        state.service[winner] = incoming
        state.serving = winner
        setState = state
    }

    mutating func recordTimeout(team: TeamSide, requesting: Int, opponent: Int) {
        guard var state = setState else { return }
        let index = state.timeouts[team, default: 0]
        guard index < 2 else { return }
        // 3.7 requesting team's score first.
        marks.append(.timeout(set: state.index, team: team, index: index, score: "\(requesting):\(opponent)"))
        state.timeouts[team] = index + 1
        setState = state
    }

    mutating func recordSubstitution(team: TeamSide, playerOut: UUID, playerIn: UUID, slot: Int, session: MatchSession) {
        guard var state = setState, let set = session.state.sets.last(where: { $0.index == state.index }) else { return }
        let column = startingColumn(team: team, playerOut: playerOut, fallback: slot, set: set)
        let starterJersey = state.starters[team]?[column]
        let incomingJersey = config.team(team).player(id: playerIn)?.jerseyNumber ?? 0
        let returning = incomingJersey == starterJersey
        let scoreTeam = set.score(for: team)
        let scoreOpp = set.score(for: team.opponent)
        // 3.6.b / 3.6.e substituting team's score on the left.
        let score = "\(scoreTeam):\(scoreOpp)"
        let afterChange = panelAfterChange(state: state, team: team)

        if returning {
            // 3.6.c circle the substitute who is leaving; 3.6.d lower score box.
            marks.append(.circleJersey(set: state.index, team: team, column: column, returning: false, afterChange: afterChange))
            marks.append(.substituteScore(set: state.index, team: team, column: column, score: score, returning: true, afterChange: afterChange))
            state.subsOnCourt[team]?[column] = nil
        } else {
            marks.append(.substitute(set: state.index, team: team, column: column, jersey: incomingJersey, returning: false, afterChange: afterChange))
            marks.append(.substituteScore(set: state.index, team: team, column: column, score: score, returning: false, afterChange: afterChange))
            state.subsOnCourt[team, default: [:]][column] = incomingJersey
        }
        state.subCount[team, default: 0] += 1
        setState = state
    }

    func startingColumn(team: TeamSide, playerOut: UUID, fallback: Int, set: SetState) -> Int {
        let starting = team == .home ? set.startingLineupHome : set.startingLineupAway
        if let index = starting.slots.firstIndex(of: playerOut) {
            return index
        }
        if let pair = set.pairs(for: team).first(where: { $0.substituteId == playerOut || $0.starterId == playerOut }),
           let index = starting.slots.firstIndex(of: pair.starterId) {
            return index
        }
        return fallback
    }

    mutating func recordSanction(team: TeamSide, card: CardType, target: SanctionTarget, session: MatchSession) {
        let set = session.state.currentSet ?? session.state.sets.last
        let mark: String
        if case .player(let id) = target {
            mark = "\(config.player(id: id)?.jerseyNumber ?? 0)"
        } else {
            mark = target.scoresheetMark ?? "C"
        }
        let column: FIVBSanctionColumn
        switch card {
        case .yellow: column = .warning
        case .red: column = .penalty
        case .expulsion: column = .expulsion
        case .disqualification: column = .disqualification
        }
        // 3.8.b score at the moment of the sanction, Team A first.
        let scoreA = set?.score(for: teamASide) ?? 0
        let scoreB = set?.score(for: teamBSide) ?? 0
        let score = "\(scoreA):\(scoreB)"
        let row = marks.filter {
            if case .sanction = $0 { return true }
            return false
        }.count
        marks.append(.sanction(row: row, mark: mark, column: column, team: team, set: set?.index ?? 0, score: score))
    }

    mutating func applyCourtChange(session: MatchSession) {
        guard var state = setState, state.index == 5, let set = session.state.sets.last(where: { $0.index == 5 }) else { return }
        state.changedCourts = true
        state.leftScoreAtChange = set.score(for: state.leftTeamAtStart)
        let leftNow = state.homeOnLeft ? TeamSide.away : TeamSide.home
        marks.append(.teamOnSide(set: 5, left: leftNow, afterChange: true))
        // 3.5.d points at change for the team that started on the left.
        marks.append(.pointsAtChange(state.leftScoreAtChange))
        for column in 0..<6 {
            if let jersey = state.starters[state.leftTeamAtStart]?[column] {
                marks.append(.startingPlayer(set: 5, team: state.leftTeamAtStart, column: column, jersey: jersey, afterChange: true))
            }
            if let sub = state.subsOnCourt[state.leftTeamAtStart]?[column] {
                marks.append(.substitute(set: 5, team: state.leftTeamAtStart, column: column, jersey: sub, returning: false, afterChange: true))
            }
        }
        if let track = state.service[state.leftTeamAtStart], state.serving == state.leftTeamAtStart {
            var updated = track
            updated.afterChange = true
            state.service[state.leftTeamAtStart] = updated
        }
        setState = state
    }

    mutating func finishSet(winner: TeamSide, home: Int, away: Int, timestamp: Date, session: MatchSession) {
        guard let state = setState else { return }
        texts.append(FIVBAnchoredText(anchor: .setEnd, value: timeString(timestamp), setIndex: state.index))
        matchEnd = timestamp

        cancelUnusedPoints(state: state, home: home, away: away)

        // 3.4.f circle last point in the last server's box.
        if winner == state.serving, let track = state.service[state.serving] {
            marks.append(.serviceScore(
                set: state.index,
                team: state.serving,
                column: track.column,
                round: track.round,
                score: winner == .home ? home : away,
                circled: true,
                afterChange: track.afterChange
            ))
        } else if let track = state.service[winner] {
            let column = track.hasServed ? (track.column + 1) % 6 : 1
            let round = track.hasServed ? track.nextRound[column, default: 1] : 1
            marks.append(.serviceScore(
                set: state.index,
                team: winner,
                column: column,
                round: round,
                score: winner == .home ? home : away,
                circled: true,
                afterChange: panelAfterChange(state: state, team: winner)
            ))
        }

        let duration = setDurationMinutes(session: session, setIndex: state.index)
        if let duration { totalSetMinutes += duration }
        results.append(
            FIVBSetResultLine(
                setIndex: state.index,
                timeoutsA: state.timeouts[teamASide, default: 0],
                timeoutsB: state.timeouts[teamBSide, default: 0],
                subsA: state.subCount[teamASide, default: 0],
                subsB: state.subCount[teamBSide, default: 0],
                winsA: winner == teamASide ? 1 : 0,
                winsB: winner == teamBSide ? 1 : 0,
                pointsA: teamASide == .home ? home : away,
                pointsB: teamBSide == .home ? home : away,
                durationMinutes: duration
            )
        )
        setState = nil
    }

    mutating func cancelUnusedPoints(state: SetMarkState, home: Int, away: Int) {
        for team in TeamSide.allCases {
            let scored = team == .home ? home : away
            if state.index == 5 {
                if team == state.leftTeamAtStart {
                    let before = state.changedCourts ? state.leftScoreAtChange : scored
                    if before < 8 {
                        for point in (before + 1)...8 {
                            marks.append(.cancelPoint(set: 5, team: team, point: point, afterChange: false))
                        }
                    }
                    if state.changedCourts {
                        let start = max(scored, state.leftScoreAtChange) + 1
                        if start <= 30 {
                            for point in start...30 {
                                marks.append(.cancelPoint(set: 5, team: team, point: point, afterChange: true))
                            }
                        }
                    }
                } else if scored < 30 {
                    for point in (scored + 1)...30 {
                        marks.append(.cancelPoint(set: 5, team: team, point: point, afterChange: false))
                    }
                }
            } else if scored < 48 {
                for point in (scored + 1)...48 {
                    marks.append(.cancelPoint(set: state.index, team: team, point: point, afterChange: false))
                }
            }
        }
    }

    mutating func finishMatch(winner: TeamSide, session: MatchSession) {
        if let start = matchStart {
            texts.append(FIVBAnchoredText(anchor: .matchStart, value: timeString(start), setIndex: nil))
        }
        if let end = matchEnd {
            texts.append(FIVBAnchoredText(anchor: .matchEnd, value: timeString(end), setIndex: nil))
            if let start = matchStart {
                let minutes = max(Int(end.timeIntervalSince(start) / 60), 0)
                texts.append(FIVBAnchoredText(anchor: .matchDuration, value: "\(minutes)", setIndex: nil))
            }
        }
        texts.append(FIVBAnchoredText(anchor: .totalSetDuration, value: "\(totalSetMinutes)", setIndex: nil))
        let name = winner == .home ? config.home.scoresheetCode : config.away.scoresheetCode
        let lost = winner == .home ? session.state.setsWonAway : session.state.setsWonHome
        texts.append(FIVBAnchoredText(anchor: .winnerName, value: name, setIndex: nil))
        texts.append(FIVBAnchoredText(anchor: .winnerSetsLost, value: "\(lost)", setIndex: nil))
    }

    func finish() -> FIVBScoresheetMarks {
        let totals = FIVBSetResultLine(
            setIndex: 0,
            timeoutsA: results.reduce(0) { $0 + $1.timeoutsA },
            timeoutsB: results.reduce(0) { $0 + $1.timeoutsB },
            subsA: results.reduce(0) { $0 + $1.subsA },
            subsB: results.reduce(0) { $0 + $1.subsB },
            winsA: results.reduce(0) { $0 + $1.winsA },
            winsB: results.reduce(0) { $0 + $1.winsB },
            pointsA: results.reduce(0) { $0 + $1.pointsA },
            pointsB: results.reduce(0) { $0 + $1.pointsB },
            durationMinutes: totalSetMinutes
        )
        let teamA = config.team(teamASide)
        let teamB = config.team(teamBSide)
        return FIVBScoresheetMarks(
            marks: marks,
            texts: texts,
            rosterA: teamA.regularPlayers.map { FIVBRosterEntry(jersey: $0.jerseyNumber, name: $0.displayName) },
            rosterB: teamB.regularPlayers.map { FIVBRosterEntry(jersey: $0.jerseyNumber, name: $0.displayName) },
            liberosA: teamA.liberos.map { FIVBRosterEntry(jersey: $0.jerseyNumber, name: $0.displayName) },
            liberosB: teamB.liberos.map { FIVBRosterEntry(jersey: $0.jerseyNumber, name: $0.displayName) },
            captainA: teamA.staff.captainId.flatMap { teamA.player(id: $0)?.jerseyNumber },
            captainB: teamB.staff.captainId.flatMap { teamB.player(id: $0)?.jerseyNumber },
            staffA: teamA.staff,
            staffB: teamB.staff,
            officials: config.officials,
            remarks: config.remarks,
            competitionName: FIVBScoresheetMarker.competitionLine(config: config),
            category: config.category,
            results: results,
            totals: totals,
            homeCode: config.home.scoresheetCode,
            awayCode: config.away.scoresheetCode,
            teamASide: teamASide,
            sidesDecided: marks.contains { mark in
                if case .teamOnSide(set: 1, left: _, afterChange: false) = mark { return true }
                return false
            }
        )
    }

    func panelAfterChange(state: SetMarkState, team: TeamSide) -> Bool {
        state.index == 5 && state.changedCourts && team == state.leftTeamAtStart
    }

    func timeString(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_GB")
        formatter.dateFormat = "HH:mm"
        return formatter.string(from: date)
    }

    func setDurationMinutes(session: MatchSession, setIndex: Int) -> Int? {
        let starts = session.events.filter {
            if case let .setStarted(index, _, _, _, _) = $0.payload { return index == setIndex }
            return false
        }
        let ends = session.events.enumerated().compactMap { _, event -> Date? in
            if case .setCompleted = event.payload { return event.timestamp }
            return nil
        }
        guard let start = starts.first?.timestamp else { return nil }
        let end = ends.dropFirst(setIndex - 1).first ?? session.events.last?.timestamp
        guard let end else { return nil }
        return max(Int(end.timeIntervalSince(start) / 60), 0)
    }
}

private struct ServiceTrack {
    var column: Int
    var round: Int
    var ticked: Bool
    var hasServed: Bool
    var afterChange: Bool
    var nextRound: [Int: Int] = [:]
}

private struct SetMarkState {
    var index: Int
    var serving: TeamSide
    var homeOnLeft: Bool
    var leftTeamAtStart: TeamSide
    var changedCourts = false
    var leftScoreAtChange = 0
    var service: [TeamSide: ServiceTrack] = [:]
    var timeouts: [TeamSide: Int] = [:]
    var subCount: [TeamSide: Int] = [:]
    var starters: [TeamSide: [Int: Int]] = [:]
    var subsOnCourt: [TeamSide: [Int: Int]] = [:]
    var pointsScored: [TeamSide: Int] = [:]

    init(index: Int, serving: TeamSide, homeOnLeft: Bool) {
        self.index = index
        self.serving = serving
        self.homeOnLeft = homeOnLeft
        self.leftTeamAtStart = homeOnLeft ? .home : .away
    }
}
