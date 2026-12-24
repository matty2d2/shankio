import Foundation

public struct FIVBSubstitutionLine: Codable, Equatable, Sendable {
    public var playerIn: Int
    public var scoreTeam: Int
    public var scoreOpponent: Int

    public init(playerIn: Int, scoreTeam: Int, scoreOpponent: Int) {
        self.playerIn = playerIn
        self.scoreTeam = scoreTeam
        self.scoreOpponent = scoreOpponent
    }
}

public struct FIVBSanctionLine: Codable, Equatable, Sendable {
    public var setIndex: Int
    public var team: TeamSide
    public var card: CardType
    public var homeScore: Int
    public var awayScore: Int
    public var playerJersey: Int?

    public init(setIndex: Int, team: TeamSide, card: CardType, homeScore: Int, awayScore: Int, playerJersey: Int?) {
        self.setIndex = setIndex
        self.team = team
        self.card = card
        self.homeScore = homeScore
        self.awayScore = awayScore
        self.playerJersey = playerJersey
    }
}

public struct FIVBTimeoutLine: Codable, Equatable, Sendable {
    public var setIndex: Int
    public var team: TeamSide
    public var requestingScore: Int
    public var opponentScore: Int

    public init(setIndex: Int, team: TeamSide, requestingScore: Int, opponentScore: Int) {
        self.setIndex = setIndex
        self.team = team
        self.requestingScore = requestingScore
        self.opponentScore = opponentScore
    }
}

public struct FIVBSetScoresheetData: Codable, Equatable, Sendable {
    public var index: Int
    public var lineupA: [Int]
    public var lineupB: [Int]
    public var pointsA: Int
    public var pointsB: Int
    public var subsA: [FIVBSubstitutionLine]
    public var subsB: [FIVBSubstitutionLine]
    public var pointsScoredA: [Int]
    public var pointsScoredB: [Int]

    public init(
        index: Int,
        lineupA: [Int],
        lineupB: [Int],
        pointsA: Int,
        pointsB: Int,
        subsA: [FIVBSubstitutionLine],
        subsB: [FIVBSubstitutionLine],
        pointsScoredA: [Int],
        pointsScoredB: [Int]
    ) {
        self.index = index
        self.lineupA = lineupA
        self.lineupB = lineupB
        self.pointsA = pointsA
        self.pointsB = pointsB
        self.subsA = subsA
        self.subsB = subsB
        self.pointsScoredA = pointsScoredA
        self.pointsScoredB = pointsScoredB
    }
}

public struct FIVBScoresheetData: Codable, Equatable, Sendable {
    public var teamAName: String
    public var teamBName: String
    public var matchDate: Date
    public var sets: [FIVBSetScoresheetData]
    public var setsWonA: Int
    public var setsWonB: Int
    public var winnerSide: TeamSide?
    public var sanctions: [FIVBSanctionLine]
    public var timeouts: [FIVBTimeoutLine]
    public var rosterA: [Int]
    public var rosterB: [Int]
    public var liberosA: [Int]
    public var liberosB: [Int]

    public init(
        teamAName: String,
        teamBName: String,
        matchDate: Date,
        sets: [FIVBSetScoresheetData],
        setsWonA: Int,
        setsWonB: Int,
        winnerSide: TeamSide?,
        sanctions: [FIVBSanctionLine],
        timeouts: [FIVBTimeoutLine],
        rosterA: [Int],
        rosterB: [Int],
        liberosA: [Int],
        liberosB: [Int]
    ) {
        self.teamAName = teamAName
        self.teamBName = teamBName
        self.matchDate = matchDate
        self.sets = sets
        self.setsWonA = setsWonA
        self.setsWonB = setsWonB
        self.winnerSide = winnerSide
        self.sanctions = sanctions
        self.timeouts = timeouts
        self.rosterA = rosterA
        self.rosterB = rosterB
        self.liberosA = liberosA
        self.liberosB = liberosB
    }
}

public enum FIVBScoresheetBuilder {
    /// Team A is the team that starts on the left; Team B is the other team.
    public static func build(config: MatchConfig, events: [MatchEvent]) -> FIVBScoresheetData {
        let session = MatchSession(config: config, events: events)
        let state = session.state
        let teamA = config.resolvedTeamASide(from: events)
        let teamB = teamA.opponent

        var sets: [FIVBSetScoresheetData] = []
        for set in state.sets {
            sets.append(
                FIVBSetScoresheetData(
                    index: set.index,
                    lineupA: jerseyLineup(teamA == .home ? set.startingLineupHome : set.startingLineupAway, config: config, side: teamA),
                    lineupB: jerseyLineup(teamB == .home ? set.startingLineupHome : set.startingLineupAway, config: config, side: teamB),
                    pointsA: set.score(for: teamA),
                    pointsB: set.score(for: teamB),
                    subsA: substitutions(events: events, config: config, setIndex: set.index, team: teamA),
                    subsB: substitutions(events: events, config: config, setIndex: set.index, team: teamB),
                    pointsScoredA: pointRun(events: events, config: config, setIndex: set.index, team: teamA),
                    pointsScoredB: pointRun(events: events, config: config, setIndex: set.index, team: teamB)
                )
            )
        }

        let sanctions = state.sanctions.map { sanction in
            FIVBSanctionLine(
                setIndex: sanction.setIndex,
                team: sanction.team,
                card: sanction.card,
                homeScore: sanction.homeScore,
                awayScore: sanction.awayScore,
                playerJersey: jersey(for: sanction.target, config: config)
            )
        }

        let timeouts = state.sets.flatMap { set in
            set.timeouts.map { record in
                FIVBTimeoutLine(
                    setIndex: set.index,
                    team: record.team,
                    requestingScore: record.requestingScore,
                    opponentScore: record.opponentScore
                )
            }
        }

        return FIVBScoresheetData(
            teamAName: config.team(teamA).name,
            teamBName: config.team(teamB).name,
            matchDate: config.createdAt,
            sets: sets,
            setsWonA: teamA == .home ? state.setsWonHome : state.setsWonAway,
            setsWonB: teamB == .home ? state.setsWonHome : state.setsWonAway,
            winnerSide: state.winner,
            sanctions: sanctions,
            timeouts: timeouts,
            rosterA: config.team(teamA).regularPlayers.map(\.jerseyNumber),
            rosterB: config.team(teamB).regularPlayers.map(\.jerseyNumber),
            liberosA: config.team(teamA).liberos.map(\.jerseyNumber),
            liberosB: config.team(teamB).liberos.map(\.jerseyNumber)
        )
    }

    private static func jerseyLineup(_ lineup: RotationLineup, config: MatchConfig, side: TeamSide) -> [Int] {
        lineup.slots.compactMap { config.team(side).player(id: $0)?.jerseyNumber }
    }

    private static func jersey(for target: SanctionTarget, config: MatchConfig) -> Int? {
        if case .player(let id) = target { return config.player(id: id)?.jerseyNumber }
        return nil
    }

    private static func substitutions(
        events: [MatchEvent],
        config: MatchConfig,
        setIndex: Int,
        team: TeamSide
    ) -> [FIVBSubstitutionLine] {
        var prefix: [MatchEvent] = []
        var lines: [FIVBSubstitutionLine] = []
        for event in events {
            prefix.append(event)
            guard case let .substitution(side, _, playerIn, _, _) = event.payload, side == team else { continue }
            let session = MatchSession(config: config, events: prefix)
            guard activeSetIndex(session: session, after: event) == setIndex else { continue }
            let scores = scoresForSet(session: session, setIndex: setIndex, fallback: session.state.currentSet)
            let scoreTeam = team == .home ? scores.home : scores.away
            let scoreOpp = team == .home ? scores.away : scores.home
            let jersey = config.team(team).player(id: playerIn)?.jerseyNumber ?? 0
            lines.append(FIVBSubstitutionLine(playerIn: jersey, scoreTeam: scoreTeam, scoreOpponent: scoreOpp))
        }
        return lines
    }

    private static func pointRun(
        events: [MatchEvent],
        config: MatchConfig,
        setIndex: Int,
        team: TeamSide
    ) -> [Int] {
        var prefix: [MatchEvent] = []
        var totals: [Int] = []
        for event in events {
            prefix.append(event)
            let session = MatchSession(config: config, events: prefix)
            guard activeSetIndex(session: session, after: event) == setIndex,
                  let set = session.state.currentSet ?? session.state.sets.first(where: { $0.index == setIndex })
            else { continue }

            switch event.payload {
            case let .rallyWon(scoring, _, _, _, _, _) where scoring == team:
                totals.append(set.score(for: team))
            case let .sanction(_, card, _, awarded, _, _, _) where card == .red && awarded == team:
                totals.append(set.score(for: team))
            default:
                break
            }
        }
        return totals
    }

    private static func activeSetIndex(session: MatchSession, after event: MatchEvent) -> Int? {
        if let set = session.state.currentSet { return set.index }
        if case let .setCompleted(_, home, away) = event.payload {
            _ = home; _ = away
            return session.state.sets.last?.index
        }
        return session.state.sets.last?.index
    }

    private static func scoresForSet(session: MatchSession, setIndex: Int, fallback: SetState?) -> (home: Int, away: Int) {
        if let set = session.state.sets.first(where: { $0.index == setIndex }) {
            return (set.scoreHome, set.scoreAway)
        }
        if let fallback { return (fallback.scoreHome, fallback.scoreAway) }
        return (0, 0)
    }
}