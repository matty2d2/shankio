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

    public enum Payload: Codable, Equatable, Sendable {
        case matchConfigured
        case setStarted(
            setIndex: Int,
            lineupHome: RotationLineup,
            lineupAway: RotationLineup,
            firstServer: TeamSide,
            homeCourtSide: CourtSide
        )
        case rallyWon(team: TeamSide, serverPlayerId: UUID?, wasSideOut: Bool)
        case scoreOverride(home: Int, away: Int, reason: String)
        case substitution(team: TeamSide, playerOut: UUID, playerIn: UUID, slotIndex: Int)
        case liberoReplace(team: TeamSide, playerOut: UUID, playerIn: UUID, slotIndex: Int)
        case timeout(team: TeamSide, requestingScore: Int, opponentScore: Int)
        case sanction(team: TeamSide, card: CardType, target: SanctionTarget, awardedPointTo: TeamSide?)
        case sideChangeAcknowledged(reason: SideChangeReason)
        case setCompleted(winner: TeamSide, homeScore: Int, awayScore: Int)
        case matchCompleted(winner: TeamSide)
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
