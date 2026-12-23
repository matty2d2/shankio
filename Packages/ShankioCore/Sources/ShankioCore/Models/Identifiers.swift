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
    case coach
    case assistantCoach1
    case assistantCoach2
    case teamTherapist
    case medicalDoctor
    case delay
    /// Legacy bench/staff sanction. Treated as coach on the scoresheet.
    case bench

    public var scoresheetMark: String? {
        switch self {
        case .player:
            return nil
        case .coach, .bench:
            return "C"
        case .assistantCoach1:
            return "AC1"
        case .assistantCoach2:
            return "AC2"
        case .teamTherapist:
            return "T"
        case .medicalDoctor:
            return "M"
        case .delay:
            return "D"
        }
    }

    public var staffTitle: String? {
        switch self {
        case .player:
            return nil
        case .coach, .bench:
            return "Coach"
        case .assistantCoach1:
            return "Assistant Coach 1"
        case .assistantCoach2:
            return "Assistant Coach 2"
        case .teamTherapist:
            return "Team Therapist"
        case .medicalDoctor:
            return "Medical Doctor"
        case .delay:
            return "Delay"
        }
    }
}

public enum NonPlayerSanction: String, CaseIterable, Identifiable, Sendable, Hashable {
    case coach
    case assistantCoach1
    case assistantCoach2
    case teamTherapist
    case medicalDoctor
    case delay

    public var id: String { rawValue }

    public var title: String {
        sanctionTarget.staffTitle ?? rawValue
    }

    public var sanctionTarget: SanctionTarget {
        switch self {
        case .coach: return .coach
        case .assistantCoach1: return .assistantCoach1
        case .assistantCoach2: return .assistantCoach2
        case .teamTherapist: return .teamTherapist
        case .medicalDoctor: return .medicalDoctor
        case .delay: return .delay
        }
    }
}

public struct PlayerID: Hashable, Codable, Sendable {
    public var rawValue: UUID

    public init(_ rawValue: UUID = UUID()) {
        self.rawValue = rawValue
    }
}
