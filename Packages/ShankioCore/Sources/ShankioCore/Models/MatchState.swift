import Foundation

public struct SubstitutionPair: Codable, Equatable, Sendable, Hashable {
    public var starterId: UUID
    public var substituteId: UUID
    public var starterOnCourt: Bool

    public init(starterId: UUID, substituteId: UUID, starterOnCourt: Bool) {
        self.starterId = starterId
        self.substituteId = substituteId
        self.starterOnCourt = starterOnCourt
    }
}

public struct LiberoState: Codable, Equatable, Sendable, Hashable {
    public var designated: [UUID]
    public var onCourtLibero: UUID?
    public var coveredPlayer: UUID?
    public var lastSwapRallyCount: Int?

    public init(
        designated: [UUID] = [],
        onCourtLibero: UUID? = nil,
        coveredPlayer: UUID? = nil,
        lastSwapRallyCount: Int? = nil
    ) {
        self.designated = designated
        self.onCourtLibero = onCourtLibero
        self.coveredPlayer = coveredPlayer
        self.lastSwapRallyCount = lastSwapRallyCount
    }
}

public struct TimeoutRecord: Codable, Equatable, Sendable, Hashable, Identifiable {
    public var id: UUID
    public var team: TeamSide
    public var requestingScore: Int
    public var opponentScore: Int
    public var timestamp: Date

    public init(
        id: UUID = UUID(),
        team: TeamSide,
        requestingScore: Int,
        opponentScore: Int,
        timestamp: Date = Date()
    ) {
        self.id = id
        self.team = team
        self.requestingScore = requestingScore
        self.opponentScore = opponentScore
        self.timestamp = timestamp
    }

    /// Official scoresheet order: requesting team's score first.
    public var scoresheetLabel: String {
        "\(requestingScore):\(opponentScore)"
    }
}

public struct SanctionRecord: Codable, Equatable, Sendable, Hashable, Identifiable {
    public var id: UUID
    public var team: TeamSide
    public var card: CardType
    public var target: SanctionTarget
    public var timestamp: Date
    public var setIndex: Int
    public var homeScore: Int
    public var awayScore: Int

    public init(
        id: UUID = UUID(),
        team: TeamSide,
        card: CardType,
        target: SanctionTarget,
        timestamp: Date = Date(),
        setIndex: Int,
        homeScore: Int,
        awayScore: Int
    ) {
        self.id = id
        self.team = team
        self.card = card
        self.target = target
        self.timestamp = timestamp
        self.setIndex = setIndex
        self.homeScore = homeScore
        self.awayScore = awayScore
    }
}

public struct SetState: Codable, Equatable, Sendable {
    public var index: Int
    public var scoreHome: Int
    public var scoreAway: Int
    public var lineupHome: RotationLineup
    public var lineupAway: RotationLineup
    public var startingLineupHome: RotationLineup
    public var startingLineupAway: RotationLineup
    public var servingTeam: TeamSide
    public var homeCourtSide: CourtSide
    public var subsUsedHome: Int
    public var subsUsedAway: Int
    public var timeoutsUsedHome: Int
    public var timeoutsUsedAway: Int
    public var pairsHome: [SubstitutionPair]
    public var pairsAway: [SubstitutionPair]
    public var liberoHome: LiberoState
    public var liberoAway: LiberoState
    public var timeouts: [TimeoutRecord]
    public var isComplete: Bool
    public var winner: TeamSide?
    public var rallyCount: Int
    public var indoorEightPrompted: Bool
    public var lastBeachSideChangeTotal: Int
    public var scoreWasOverridden: Bool

    public init(
        index: Int,
        lineupHome: RotationLineup,
        lineupAway: RotationLineup,
        servingTeam: TeamSide,
        homeCourtSide: CourtSide,
        designatedLiberosHome: [UUID],
        designatedLiberosAway: [UUID]
    ) {
        self.index = index
        self.scoreHome = 0
        self.scoreAway = 0
        self.lineupHome = lineupHome
        self.lineupAway = lineupAway
        self.startingLineupHome = lineupHome
        self.startingLineupAway = lineupAway
        self.servingTeam = servingTeam
        self.homeCourtSide = homeCourtSide
        self.subsUsedHome = 0
        self.subsUsedAway = 0
        self.timeoutsUsedHome = 0
        self.timeoutsUsedAway = 0
        self.pairsHome = []
        self.pairsAway = []
        self.liberoHome = LiberoState(designated: designatedLiberosHome)
        self.liberoAway = LiberoState(designated: designatedLiberosAway)
        self.timeouts = []
        self.isComplete = false
        self.winner = nil
        self.rallyCount = 0
        self.indoorEightPrompted = false
        self.lastBeachSideChangeTotal = 0
        self.scoreWasOverridden = false
    }

    public func score(for team: TeamSide) -> Int {
        team == .home ? scoreHome : scoreAway
    }

    public mutating func setScore(_ value: Int, for team: TeamSide) {
        if team == .home {
            scoreHome = value
        } else {
            scoreAway = value
        }
    }

    public func lineup(for team: TeamSide) -> RotationLineup {
        team == .home ? lineupHome : lineupAway
    }

    public mutating func setLineup(_ lineup: RotationLineup, for team: TeamSide) {
        if team == .home {
            lineupHome = lineup
        } else {
            lineupAway = lineup
        }
    }

    public func subsUsed(for team: TeamSide) -> Int {
        team == .home ? subsUsedHome : subsUsedAway
    }

    public mutating func setSubsUsed(_ value: Int, for team: TeamSide) {
        if team == .home {
            subsUsedHome = value
        } else {
            subsUsedAway = value
        }
    }

    public func timeoutsUsed(for team: TeamSide) -> Int {
        team == .home ? timeoutsUsedHome : timeoutsUsedAway
    }

    public mutating func setTimeoutsUsed(_ value: Int, for team: TeamSide) {
        if team == .home {
            timeoutsUsedHome = value
        } else {
            timeoutsUsedAway = value
        }
    }

    public func pairs(for team: TeamSide) -> [SubstitutionPair] {
        team == .home ? pairsHome : pairsAway
    }

    public mutating func setPairs(_ pairs: [SubstitutionPair], for team: TeamSide) {
        if team == .home {
            pairsHome = pairs
        } else {
            pairsAway = pairs
        }
    }

    public func libero(for team: TeamSide) -> LiberoState {
        team == .home ? liberoHome : liberoAway
    }

    public mutating func setLibero(_ state: LiberoState, for team: TeamSide) {
        if team == .home {
            liberoHome = state
        } else {
            liberoAway = state
        }
    }

    public var awayCourtSide: CourtSide { homeCourtSide.opposite }

    public func courtSide(for team: TeamSide) -> CourtSide {
        team == .home ? homeCourtSide : awayCourtSide
    }

    public var totalPoints: Int { scoreHome + scoreAway }
}

public struct MatchState: Codable, Equatable, Sendable {
    public var config: MatchConfig
    public var phase: MatchPhase
    public var sets: [SetState]
    public var setsWonHome: Int
    public var setsWonAway: Int
    public var pendingSideChange: SideChangePrompt?
    public var sanctions: [SanctionRecord]
    public var nextSetIndex: Int
    public var suggestedFirstServer: TeamSide
    public var suggestedHomeCourtSide: CourtSide
    public var captainHome: UUID?
    public var captainAway: UUID?

    public init(config: MatchConfig) {
        self.config = config
        self.phase = .awaitingLineup
        self.sets = []
        self.setsWonHome = 0
        self.setsWonAway = 0
        self.pendingSideChange = nil
        self.sanctions = []
        self.nextSetIndex = 1
        self.suggestedFirstServer = .home
        self.suggestedHomeCourtSide = config.homeStartsOn
        self.captainHome = config.home.staff.captainId
        self.captainAway = config.away.staff.captainId
    }

    public func captain(for team: TeamSide) -> UUID? {
        team == .home ? captainHome : captainAway
    }

    public mutating func setCaptain(_ playerId: UUID?, for team: TeamSide) {
        if team == .home {
            captainHome = playerId
        } else {
            captainAway = playerId
        }
    }

    public var currentSet: SetState? { sets.last }

    public var currentSetIndex: Int? { currentSet?.index }

    public func setsWon(for team: TeamSide) -> Int {
        team == .home ? setsWonHome : setsWonAway
    }

    public var isDecidingSet: Bool {
        setsWonHome == config.preset.setsToWin - 1 && setsWonAway == config.preset.setsToWin - 1
    }

    public var winner: TeamSide? {
        if setsWonHome >= config.preset.setsToWin { return .home }
        if setsWonAway >= config.preset.setsToWin { return .away }
        return nil
    }

    public func expectedServerId() -> UUID? {
        currentSet?.lineup(for: currentSet!.servingTeam).server
    }
}
