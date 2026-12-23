import Foundation

public struct Player: Identifiable, Codable, Hashable, Sendable {
    public var id: UUID
    public var jerseyNumber: Int
    public var displayName: String
    public var isLibero: Bool

    public init(
        id: UUID = UUID(),
        jerseyNumber: Int,
        displayName: String = "",
        isLibero: Bool = false
    ) {
        self.id = id
        self.jerseyNumber = jerseyNumber
        self.displayName = displayName
        self.isLibero = isLibero
    }

    public var isFilled: Bool { jerseyNumber > 0 }

    public var shortLabel: String {
        if displayName.isEmpty {
            return "#\(jerseyNumber)"
        }
        return "#\(jerseyNumber) \(displayName)"
    }
}

public struct TeamStaff: Codable, Hashable, Sendable, Equatable {
    public var captainId: UUID?
    public var coach: String
    public var assistantCoach1: String
    public var assistantCoach2: String
    public var therapist: String
    public var medicalDoctor: String
    public var captainSignaturePNG: Data?
    public var coachSignaturePNG: Data?

    public init(
        captainId: UUID? = nil,
        coach: String = "",
        assistantCoach1: String = "",
        assistantCoach2: String = "",
        therapist: String = "",
        medicalDoctor: String = "",
        captainSignaturePNG: Data? = nil,
        coachSignaturePNG: Data? = nil
    ) {
        self.captainId = captainId
        self.coach = coach
        self.assistantCoach1 = assistantCoach1
        self.assistantCoach2 = assistantCoach2
        self.therapist = therapist
        self.medicalDoctor = medicalDoctor
        self.captainSignaturePNG = captainSignaturePNG
        self.coachSignaturePNG = coachSignaturePNG
    }

    private enum CodingKeys: String, CodingKey {
        case captainId, coach, assistantCoach1, assistantCoach2, therapist, medicalDoctor
        case captainSignaturePNG, coachSignaturePNG
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        captainId = try container.decodeIfPresent(UUID.self, forKey: .captainId)
        coach = try container.decodeIfPresent(String.self, forKey: .coach) ?? ""
        assistantCoach1 = try container.decodeIfPresent(String.self, forKey: .assistantCoach1) ?? ""
        assistantCoach2 = try container.decodeIfPresent(String.self, forKey: .assistantCoach2) ?? ""
        therapist = try container.decodeIfPresent(String.self, forKey: .therapist) ?? ""
        medicalDoctor = try container.decodeIfPresent(String.self, forKey: .medicalDoctor) ?? ""
        captainSignaturePNG = try container.decodeIfPresent(Data.self, forKey: .captainSignaturePNG)
        coachSignaturePNG = try container.decodeIfPresent(Data.self, forKey: .coachSignaturePNG)
    }
}

public struct Team: Identifiable, Codable, Hashable, Sendable {
    public var id: UUID
    public var name: String
    public var code: String
    public var colorHex: String
    public var players: [Player]
    public var staff: TeamStaff

    public init(
        id: UUID = UUID(),
        name: String,
        code: String = "",
        colorHex: String,
        players: [Player],
        staff: TeamStaff = TeamStaff()
    ) {
        self.id = id
        self.name = name
        self.code = Team.normalizedCode(code, fallbackName: name)
        self.colorHex = colorHex
        self.players = players
        self.staff = staff
    }

    public var scoresheetCode: String {
        Team.normalizedCode(code, fallbackName: name)
    }

    public static func normalizedCode(_ raw: String, fallbackName: String) -> String {
        let cleaned = raw.uppercased().filter { $0.isLetter || $0.isNumber }
        if cleaned.count >= 3 {
            return String(cleaned.prefix(3))
        }
        let fromName = fallbackName.uppercased().filter { $0.isLetter || $0.isNumber }
        let padded = (cleaned + fromName + "XXX")
        return String(padded.prefix(3))
    }

    public static func isValidCode(_ raw: String) -> Bool {
        let cleaned = raw.uppercased().filter { $0.isLetter || $0.isNumber }
        return cleaned.count == 3
    }

    private enum CodingKeys: String, CodingKey {
        case id, name, code, colorHex, players, staff
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        name = try container.decode(String.self, forKey: .name)
        colorHex = try container.decode(String.self, forKey: .colorHex)
        players = try container.decode([Player].self, forKey: .players)
        let rawCode = try container.decodeIfPresent(String.self, forKey: .code) ?? ""
        code = Team.normalizedCode(rawCode, fallbackName: name)
        staff = try container.decodeIfPresent(TeamStaff.self, forKey: .staff) ?? TeamStaff()
    }

    public func player(id: UUID) -> Player? {
        players.first { $0.id == id }
    }

    public var filledPlayers: [Player] {
        players.filter(\.isFilled)
    }

    public var liberos: [Player] {
        players.filter { $0.isLibero && $0.isFilled }
    }

    public var regularPlayers: [Player] {
        players.filter { !$0.isLibero && $0.isFilled }
    }
}
