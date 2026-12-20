import Foundation

public enum TeamSide: String, Codable, Sendable, CaseIterable, Hashable {
    case home
    case away

    public var opponent: TeamSide {
        self == .home ? .away : .home
    }
}

public enum CourtSide: String, Codable, Sendable, Hashable {
    case left
    case right

    public var opposite: CourtSide {
        self == .left ? .right : .left
    }
}

public enum Discipline: String, Codable, Sendable, Hashable {
    case indoor
    case beach
}

public enum MatchPhase: String, Codable, Sendable, Hashable {
    case awaitingLineup
    case inPlay
    case setBreak
    case complete
}

public enum CardType: String, Codable, Sendable, Hashable, CaseIterable {
    case yellow
    case red
    case expulsion
    case disqualification
}

public enum SanctionTarget: Codable, Sendable, Hashable, Equatable {
    case player(UUID)
    case bench
}

public struct PlayerID: Hashable, Codable, Sendable {
    public var rawValue: UUID

    public init(_ rawValue: UUID = UUID()) {
        self.rawValue = rawValue
    }
}
