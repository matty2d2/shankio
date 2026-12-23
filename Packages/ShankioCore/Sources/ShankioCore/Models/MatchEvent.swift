import Foundation

public struct MatchEvent: Identifiable, Codable, Equatable, Sendable {
    public var id: UUID
    public var timestamp: Date
    public var payload: Payload

    public init(id: UUID = UUID(), timestamp: Date = Date(), payload: Payload) {
        self.id = id
        self.timestamp = timestamp
        self.payload = payload
    }

    public enum Payload: Equatable, Sendable {
        case matchConfigured
        case setStarted(
            setIndex: Int,
            lineupHome: RotationLineup,
            lineupAway: RotationLineup,
            firstServer: TeamSide,
            homeCourtSide: CourtSide
        )
        /// `sideOutScore` is the serving team's point total written in the service box when they lose serve.
        case rallyWon(
            team: TeamSide,
            serverPlayerId: UUID?,
            wasSideOut: Bool,
            homeScore: Int,
            awayScore: Int,
            sideOutScore: Int?
        )
        case scoreOverride(home: Int, away: Int, reason: String)
        case substitution(team: TeamSide, playerOut: UUID, playerIn: UUID, slotIndex: Int, newCaptainId: UUID?)
        case liberoReplace(team: TeamSide, playerOut: UUID, playerIn: UUID, slotIndex: Int)
        case timeout(team: TeamSide, requestingScore: Int, opponentScore: Int)
        case sanction(
            team: TeamSide,
            card: CardType,
            target: SanctionTarget,
            awardedPointTo: TeamSide?,
            homeScore: Int,
            awayScore: Int,
            sideOutScore: Int?
        )
        case sideChangeAcknowledged(reason: SideChangeReason)
        case setCompleted(winner: TeamSide, homeScore: Int, awayScore: Int)
        case matchCompleted(winner: TeamSide)
    }
}

extension MatchEvent.Payload: Codable {
    private enum CodingKeys: String, CodingKey {
        case matchConfigured, setStarted, rallyWon, scoreOverride, substitution
        case liberoReplace, timeout, sanction, sideChangeAcknowledged, setCompleted, matchCompleted
    }

    private enum SetStartedKeys: String, CodingKey {
        case setIndex, lineupHome, lineupAway, firstServer, homeCourtSide
    }

    private enum RallyWonKeys: String, CodingKey {
        case team, serverPlayerId, wasSideOut, homeScore, awayScore, sideOutScore
    }

    private enum ScoreOverrideKeys: String, CodingKey {
        case home, away, reason
    }

    private enum SubstitutionKeys: String, CodingKey {
        case team, playerOut, playerIn, slotIndex, newCaptainId
    }

    private enum TimeoutKeys: String, CodingKey {
        case team, requestingScore, opponentScore
    }

    private enum SanctionKeys: String, CodingKey {
        case team, card, target, awardedPointTo, homeScore, awayScore, sideOutScore
    }

    private enum SideChangeKeys: String, CodingKey {
        case reason
    }

    private enum SetCompletedKeys: String, CodingKey {
        case winner, homeScore, awayScore
    }

    private enum MatchCompletedKeys: String, CodingKey {
        case winner
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        if container.contains(.matchConfigured) {
            self = .matchConfigured
        } else if container.contains(.setStarted) {
            let nested = try container.nestedContainer(keyedBy: SetStartedKeys.self, forKey: .setStarted)
            self = .setStarted(
                setIndex: try nested.decode(Int.self, forKey: .setIndex),
                lineupHome: try nested.decode(RotationLineup.self, forKey: .lineupHome),
                lineupAway: try nested.decode(RotationLineup.self, forKey: .lineupAway),
                firstServer: try nested.decode(TeamSide.self, forKey: .firstServer),
                homeCourtSide: try nested.decode(CourtSide.self, forKey: .homeCourtSide)
            )
        } else if container.contains(.rallyWon) {
            let nested = try container.nestedContainer(keyedBy: RallyWonKeys.self, forKey: .rallyWon)
            self = .rallyWon(
                team: try nested.decode(TeamSide.self, forKey: .team),
                serverPlayerId: try nested.decodeIfPresent(UUID.self, forKey: .serverPlayerId),
                wasSideOut: try nested.decode(Bool.self, forKey: .wasSideOut),
                homeScore: try nested.decodeIfPresent(Int.self, forKey: .homeScore) ?? 0,
                awayScore: try nested.decodeIfPresent(Int.self, forKey: .awayScore) ?? 0,
                sideOutScore: try nested.decodeIfPresent(Int.self, forKey: .sideOutScore)
            )
        } else if container.contains(.scoreOverride) {
            let nested = try container.nestedContainer(keyedBy: ScoreOverrideKeys.self, forKey: .scoreOverride)
            self = .scoreOverride(
                home: try nested.decode(Int.self, forKey: .home),
                away: try nested.decode(Int.self, forKey: .away),
                reason: try nested.decode(String.self, forKey: .reason)
            )
        } else if container.contains(.substitution) {
            let nested = try container.nestedContainer(keyedBy: SubstitutionKeys.self, forKey: .substitution)
            self = .substitution(
                team: try nested.decode(TeamSide.self, forKey: .team),
                playerOut: try nested.decode(UUID.self, forKey: .playerOut),
                playerIn: try nested.decode(UUID.self, forKey: .playerIn),
                slotIndex: try nested.decode(Int.self, forKey: .slotIndex),
                newCaptainId: try nested.decodeIfPresent(UUID.self, forKey: .newCaptainId)
            )
        } else if container.contains(.liberoReplace) {
            let nested = try container.nestedContainer(keyedBy: SubstitutionKeys.self, forKey: .liberoReplace)
            self = .liberoReplace(
                team: try nested.decode(TeamSide.self, forKey: .team),
                playerOut: try nested.decode(UUID.self, forKey: .playerOut),
                playerIn: try nested.decode(UUID.self, forKey: .playerIn),
                slotIndex: try nested.decode(Int.self, forKey: .slotIndex)
            )
        } else if container.contains(.timeout) {
            let nested = try container.nestedContainer(keyedBy: TimeoutKeys.self, forKey: .timeout)
            self = .timeout(
                team: try nested.decode(TeamSide.self, forKey: .team),
                requestingScore: try nested.decode(Int.self, forKey: .requestingScore),
                opponentScore: try nested.decode(Int.self, forKey: .opponentScore)
            )
        } else if container.contains(.sanction) {
            let nested = try container.nestedContainer(keyedBy: SanctionKeys.self, forKey: .sanction)
            self = .sanction(
                team: try nested.decode(TeamSide.self, forKey: .team),
                card: try nested.decode(CardType.self, forKey: .card),
                target: try nested.decode(SanctionTarget.self, forKey: .target),
                awardedPointTo: try nested.decodeIfPresent(TeamSide.self, forKey: .awardedPointTo),
                homeScore: try nested.decodeIfPresent(Int.self, forKey: .homeScore) ?? 0,
                awayScore: try nested.decodeIfPresent(Int.self, forKey: .awayScore) ?? 0,
                sideOutScore: try nested.decodeIfPresent(Int.self, forKey: .sideOutScore)
            )
        } else if container.contains(.sideChangeAcknowledged) {
            let nested = try container.nestedContainer(keyedBy: SideChangeKeys.self, forKey: .sideChangeAcknowledged)
            self = .sideChangeAcknowledged(reason: try nested.decode(SideChangeReason.self, forKey: .reason))
        } else if container.contains(.setCompleted) {
            let nested = try container.nestedContainer(keyedBy: SetCompletedKeys.self, forKey: .setCompleted)
            self = .setCompleted(
                winner: try nested.decode(TeamSide.self, forKey: .winner),
                homeScore: try nested.decode(Int.self, forKey: .homeScore),
                awayScore: try nested.decode(Int.self, forKey: .awayScore)
            )
        } else if container.contains(.matchCompleted) {
            let nested = try container.nestedContainer(keyedBy: MatchCompletedKeys.self, forKey: .matchCompleted)
            self = .matchCompleted(winner: try nested.decode(TeamSide.self, forKey: .winner))
        } else {
            throw DecodingError.dataCorrupted(.init(codingPath: decoder.codingPath, debugDescription: "Unknown match event payload"))
        }
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        switch self {
        case .matchConfigured:
            _ = container.nestedContainer(keyedBy: SetStartedKeys.self, forKey: .matchConfigured)
        case let .setStarted(setIndex, lineupHome, lineupAway, firstServer, homeCourtSide):
            var nested = container.nestedContainer(keyedBy: SetStartedKeys.self, forKey: .setStarted)
            try nested.encode(setIndex, forKey: .setIndex)
            try nested.encode(lineupHome, forKey: .lineupHome)
            try nested.encode(lineupAway, forKey: .lineupAway)
            try nested.encode(firstServer, forKey: .firstServer)
            try nested.encode(homeCourtSide, forKey: .homeCourtSide)
        case let .rallyWon(team, serverPlayerId, wasSideOut, homeScore, awayScore, sideOutScore):
            var nested = container.nestedContainer(keyedBy: RallyWonKeys.self, forKey: .rallyWon)
            try nested.encode(team, forKey: .team)
            try nested.encodeIfPresent(serverPlayerId, forKey: .serverPlayerId)
            try nested.encode(wasSideOut, forKey: .wasSideOut)
            try nested.encode(homeScore, forKey: .homeScore)
            try nested.encode(awayScore, forKey: .awayScore)
            try nested.encodeIfPresent(sideOutScore, forKey: .sideOutScore)
        case let .scoreOverride(home, away, reason):
            var nested = container.nestedContainer(keyedBy: ScoreOverrideKeys.self, forKey: .scoreOverride)
            try nested.encode(home, forKey: .home)
            try nested.encode(away, forKey: .away)
            try nested.encode(reason, forKey: .reason)
        case let .substitution(team, playerOut, playerIn, slotIndex, newCaptainId):
            var nested = container.nestedContainer(keyedBy: SubstitutionKeys.self, forKey: .substitution)
            try nested.encode(team, forKey: .team)
            try nested.encode(playerOut, forKey: .playerOut)
            try nested.encode(playerIn, forKey: .playerIn)
            try nested.encode(slotIndex, forKey: .slotIndex)
            try nested.encodeIfPresent(newCaptainId, forKey: .newCaptainId)
        case let .liberoReplace(team, playerOut, playerIn, slotIndex):
            var nested = container.nestedContainer(keyedBy: SubstitutionKeys.self, forKey: .liberoReplace)
            try nested.encode(team, forKey: .team)
            try nested.encode(playerOut, forKey: .playerOut)
            try nested.encode(playerIn, forKey: .playerIn)
            try nested.encode(slotIndex, forKey: .slotIndex)
        case let .timeout(team, requestingScore, opponentScore):
            var nested = container.nestedContainer(keyedBy: TimeoutKeys.self, forKey: .timeout)
            try nested.encode(team, forKey: .team)
            try nested.encode(requestingScore, forKey: .requestingScore)
            try nested.encode(opponentScore, forKey: .opponentScore)
        case let .sanction(team, card, target, awardedPointTo, homeScore, awayScore, sideOutScore):
            var nested = container.nestedContainer(keyedBy: SanctionKeys.self, forKey: .sanction)
            try nested.encode(team, forKey: .team)
            try nested.encode(card, forKey: .card)
            try nested.encode(target, forKey: .target)
            try nested.encodeIfPresent(awardedPointTo, forKey: .awardedPointTo)
            try nested.encode(homeScore, forKey: .homeScore)
            try nested.encode(awayScore, forKey: .awayScore)
            try nested.encodeIfPresent(sideOutScore, forKey: .sideOutScore)
        case let .sideChangeAcknowledged(reason):
            var nested = container.nestedContainer(keyedBy: SideChangeKeys.self, forKey: .sideChangeAcknowledged)
            try nested.encode(reason, forKey: .reason)
        case let .setCompleted(winner, homeScore, awayScore):
            var nested = container.nestedContainer(keyedBy: SetCompletedKeys.self, forKey: .setCompleted)
            try nested.encode(winner, forKey: .winner)
            try nested.encode(homeScore, forKey: .homeScore)
            try nested.encode(awayScore, forKey: .awayScore)
        case let .matchCompleted(winner):
            var nested = container.nestedContainer(keyedBy: MatchCompletedKeys.self, forKey: .matchCompleted)
            try nested.encode(winner, forKey: .winner)
        }
    }
}

public enum SideChangeReason: String, Codable, Sendable, Hashable {
    case betweenSets
    case indoorDecidingEight
    case beachDecidingMultipleOfFive
}

public struct SideChangePrompt: Codable, Equatable, Sendable, Hashable {
    public var reason: SideChangeReason
    public var message: String

    public init(reason: SideChangeReason, message: String) {
        self.reason = reason
        self.message = message
    }
}
