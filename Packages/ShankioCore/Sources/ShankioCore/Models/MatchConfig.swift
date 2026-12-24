import Foundation

public enum ScoresheetRemarks {
    public static let maxLines = 7

    public static func clamped(_ text: String) -> String {
        let normalized = text.replacingOccurrences(of: "\r\n", with: "\n")
        let lines = normalized.split(separator: "\n", omittingEmptySubsequences: false)
        guard lines.count > maxLines else { return normalized }
        return lines.prefix(maxLines).joined(separator: "\n")
    }
}

public struct MatchOfficials: Codable, Equatable, Sendable {
    public var firstReferee: String
    public var secondReferee: String
    public var scorer: String
    public var assistantScorer: String
    public var lineJudge1: String
    public var lineJudge2: String
    public var lineJudge3: String
    public var lineJudge4: String
    public var firstRefereeSignaturePNG: Data?
    public var secondRefereeSignaturePNG: Data?
    public var scorerSignaturePNG: Data?
    public var assistantScorerSignaturePNG: Data?

    public init(
        firstReferee: String = "",
        secondReferee: String = "",
        scorer: String = "",
        assistantScorer: String = "",
        lineJudge1: String = "",
        lineJudge2: String = "",
        lineJudge3: String = "",
        lineJudge4: String = "",
        firstRefereeSignaturePNG: Data? = nil,
        secondRefereeSignaturePNG: Data? = nil,
        scorerSignaturePNG: Data? = nil,
        assistantScorerSignaturePNG: Data? = nil
    ) {
        self.firstReferee = firstReferee
        self.secondReferee = secondReferee
        self.scorer = scorer
        self.assistantScorer = assistantScorer
        self.lineJudge1 = lineJudge1
        self.lineJudge2 = lineJudge2
        self.lineJudge3 = lineJudge3
        self.lineJudge4 = lineJudge4
        self.firstRefereeSignaturePNG = firstRefereeSignaturePNG
        self.secondRefereeSignaturePNG = secondRefereeSignaturePNG
        self.scorerSignaturePNG = scorerSignaturePNG
        self.assistantScorerSignaturePNG = assistantScorerSignaturePNG
    }

    private enum CodingKeys: String, CodingKey {
        case firstReferee, secondReferee, scorer, assistantScorer
        case lineJudge1, lineJudge2, lineJudge3, lineJudge4
        case firstRefereeSignaturePNG, secondRefereeSignaturePNG
        case scorerSignaturePNG, assistantScorerSignaturePNG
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
        firstRefereeSignaturePNG = try container.decodeIfPresent(Data.self, forKey: .firstRefereeSignaturePNG)
        secondRefereeSignaturePNG = try container.decodeIfPresent(Data.self, forKey: .secondRefereeSignaturePNG)
        scorerSignaturePNG = try container.decodeIfPresent(Data.self, forKey: .scorerSignaturePNG)
        assistantScorerSignaturePNG = try container.decodeIfPresent(Data.self, forKey: .assistantScorerSignaturePNG)
    }

    public var namedApprovalOfficials: [OfficialApprovalRole] {
        var roles: [OfficialApprovalRole] = []
        if !firstReferee.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            roles.append(.firstReferee)
        }
        if !secondReferee.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            roles.append(.secondReferee)
        }
        if !scorer.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            roles.append(.scorer)
        }
        if !assistantScorer.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            roles.append(.assistantScorer)
        }
        return roles
    }

    public func signaturePNG(for role: OfficialApprovalRole) -> Data? {
        switch role {
        case .firstReferee: return firstRefereeSignaturePNG
        case .secondReferee: return secondRefereeSignaturePNG
        case .scorer: return scorerSignaturePNG
        case .assistantScorer: return assistantScorerSignaturePNG
        }
    }

    public mutating func setSignaturePNG(_ data: Data?, for role: OfficialApprovalRole) {
        switch role {
        case .firstReferee: firstRefereeSignaturePNG = data
        case .secondReferee: secondRefereeSignaturePNG = data
        case .scorer: scorerSignaturePNG = data
        case .assistantScorer: assistantScorerSignaturePNG = data
        }
    }

    public var hasRequiredOfficialSignatures: Bool {
        namedApprovalOfficials.allSatisfy { signaturePNG(for: $0) != nil }
    }
}

public enum OfficialApprovalRole: String, Codable, Sendable, CaseIterable, Identifiable {
    case firstReferee
    case secondReferee
    case scorer
    case assistantScorer

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .firstReferee: return "1st referee"
        case .secondReferee: return "2nd referee"
        case .scorer: return "Scorer"
        case .assistantScorer: return "Assistant scorer"
        }
    }

    public var approvalRow: Int {
        switch self {
        case .firstReferee: return 0
        case .secondReferee: return 1
        case .scorer: return 2
        case .assistantScorer: return 3
        }
    }
}

public enum MatchCategory: String, Codable, Sendable, CaseIterable, Identifiable {
    case men
    case women
    case mixed

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .men: return "Men"
        case .women: return "Women"
        case .mixed: return "Mixed"
        }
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
    public var remarks: String
    public var officialsSignedOff: Bool
    public var competitionName: String
    public var category: MatchCategory?

    public init(
        id: UUID = UUID(),
        createdAt: Date = Date(),
        home: Team,
        away: Team,
        preset: RulePreset,
        homeStartsOn: CourtSide = .left,
        officials: MatchOfficials = MatchOfficials(),
        remarks: String = "",
        officialsSignedOff: Bool = false,
        competitionName: String = "",
        category: MatchCategory? = nil
    ) {
        self.id = id
        self.createdAt = createdAt
        self.home = home
        self.away = away
        self.preset = preset
        self.homeStartsOn = homeStartsOn
        self.officials = officials
        self.remarks = remarks
        self.officialsSignedOff = officialsSignedOff
        self.competitionName = competitionName
        self.category = category
    }

    private enum CodingKeys: String, CodingKey {
        case id, createdAt, home, away, preset, homeStartsOn, officials, remarks, officialsSignedOff
        case competitionName, category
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
        remarks = try container.decodeIfPresent(String.self, forKey: .remarks) ?? ""
        officialsSignedOff = try container.decodeIfPresent(Bool.self, forKey: .officialsSignedOff) ?? false
        competitionName = try container.decodeIfPresent(String.self, forKey: .competitionName) ?? ""
        category = try container.decodeIfPresent(MatchCategory.self, forKey: .category)
    }

    /// Team A is the team that starts on the left of the first referee.
    public var teamASide: TeamSide {
        homeStartsOn == .left ? .home : .away
    }

    /// Prefer the first set's starting court side once the lineup has been confirmed.
    public func resolvedTeamASide(from events: [MatchEvent]) -> TeamSide {
        for event in events {
            if case let .setStarted(setIndex, _, _, _, homeCourtSide) = event.payload, setIndex == 1 {
                return homeCourtSide == .left ? .home : .away
            }
        }
        return teamASide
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
