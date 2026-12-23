import Foundation

public struct MatchOfficials: Codable, Equatable, Sendable {
    public var firstReferee: String
    public var secondReferee: String
    public var scorer: String
    public var assistantScorer: String
    public var lineJudge1: String
    public var lineJudge2: String
    public var lineJudge3: String
    public var lineJudge4: String

    public init(
        firstReferee: String = "",
        secondReferee: String = "",
        scorer: String = "",
        assistantScorer: String = "",
        lineJudge1: String = "",
        lineJudge2: String = "",
        lineJudge3: String = "",
        lineJudge4: String = ""
    ) {
        self.firstReferee = firstReferee
        self.secondReferee = secondReferee
        self.scorer = scorer
        self.assistantScorer = assistantScorer
        self.lineJudge1 = lineJudge1
        self.lineJudge2 = lineJudge2
        self.lineJudge3 = lineJudge3
        self.lineJudge4 = lineJudge4
    }

    private enum CodingKeys: String, CodingKey {
        case firstReferee, secondReferee, scorer, assistantScorer
        case lineJudge1, lineJudge2, lineJudge3, lineJudge4
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        firstReferee = try container.decodeIfPresent(String.self, forKey: .firstReferee) ?? ""
        secondReferee = try container.decodeIfPresent(String.self, forKey: .secondReferee) ?? ""
        scorer = try container.decodeIfPresent(String.self, forKey: .scorer) ?? ""
        assistantScorer = try container.decodeIfPresent(String.self, forKey: .assistantScorer) ?? ""
        lineJudge1 = try container.decodeIfPresent(String.self, forKey: .lineJudge1) ?? ""
        lineJudge2 = try container.decodeIfPresent(String.self, forKey: .lineJudge2) ?? ""
        lineJudge3 = try container.decodeIfPresent(String.self, forKey: .lineJudge3) ?? ""
        lineJudge4 = try container.decodeIfPresent(String.self, forKey: .lineJudge4) ?? ""
    }
}

public struct MatchConfig: Codable, Equatable, Sendable {
    public var id: UUID
    public var createdAt: Date
    public var home: Team
    public var away: Team
    public var preset: RulePreset
    public var homeStartsOn: CourtSide
    public var officials: MatchOfficials

    public init(
        id: UUID = UUID(),
        createdAt: Date = Date(),
        home: Team,
        away: Team,
        preset: RulePreset,
        homeStartsOn: CourtSide = .left,
        officials: MatchOfficials = MatchOfficials()
    ) {
        self.id = id
        self.createdAt = createdAt
        self.home = home
        self.away = away
        self.preset = preset
        self.homeStartsOn = homeStartsOn
        self.officials = officials
    }

    private enum CodingKeys: String, CodingKey {
        case id, createdAt, home, away, preset, homeStartsOn, officials
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        createdAt = try container.decode(Date.self, forKey: .createdAt)
        home = try container.decode(Team.self, forKey: .home)
        away = try container.decode(Team.self, forKey: .away)
        preset = try container.decode(RulePreset.self, forKey: .preset)
        homeStartsOn = try container.decode(CourtSide.self, forKey: .homeStartsOn)
        officials = try container.decodeIfPresent(MatchOfficials.self, forKey: .officials) ?? MatchOfficials()
    }

    /// Team A is the team that starts on the left of the first referee.
    public var teamASide: TeamSide {
        homeStartsOn == .left ? .home : .away
    }

    public var teamBSide: TeamSide {
        teamASide.opponent
    }

    public func designation(for side: TeamSide) -> String {
        side == teamASide ? "A" : "B"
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
