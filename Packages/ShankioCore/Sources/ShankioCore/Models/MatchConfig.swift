import Foundation

public struct MatchConfig: Codable, Equatable, Sendable {
    public var id: UUID
    public var createdAt: Date
    public var home: Team
    public var away: Team
    public var preset: RulePreset
    public var homeStartsOn: CourtSide

    public init(
        id: UUID = UUID(),
        createdAt: Date = Date(),
        home: Team,
        away: Team,
        preset: RulePreset,
        homeStartsOn: CourtSide = .left
    ) {
        self.id = id
        self.createdAt = createdAt
        self.home = home
        self.away = away
        self.preset = preset
        self.homeStartsOn = homeStartsOn
    }

    public func team(_ side: TeamSide) -> Team {
        side == .home ? home : away
    }

    public func player(id: UUID) -> Player? {
        home.player(id: id) ?? away.player(id: id)
    }

    public func side(of playerId: UUID) -> TeamSide? {
        if home.player(id: playerId) != nil { return .home }
        if away.player(id: playerId) != nil { return .away }
        return nil
    }
}
