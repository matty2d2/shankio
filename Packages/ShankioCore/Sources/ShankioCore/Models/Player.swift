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

    public var shortLabel: String {
        if displayName.isEmpty {
            return "#\(jerseyNumber)"
        }
        return "#\(jerseyNumber) \(displayName)"
    }
}

public struct Team: Identifiable, Codable, Hashable, Sendable {
    public var id: UUID
    public var name: String
    public var code: String
    public var colorHex: String
    public var players: [Player]

    public init(
        id: UUID = UUID(),
        name: String,
        code: String = "",
        colorHex: String,
        players: [Player]
    ) {
        self.id = id
        self.name = name
        self.code = Team.normalizedCode(code, fallbackName: name)
        self.colorHex = colorHex
        self.players = players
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
        case id, name, code, colorHex, players
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        name = try container.decode(String.self, forKey: .name)
        colorHex = try container.decode(String.self, forKey: .colorHex)
        players = try container.decode([Player].self, forKey: .players)
        let rawCode = try container.decodeIfPresent(String.self, forKey: .code) ?? ""
        code = Team.normalizedCode(rawCode, fallbackName: name)
    }

    public func player(id: UUID) -> Player? {
        players.first { $0.id == id }
    }

    public var liberos: [Player] {
        players.filter(\.isLibero)
    }

    public var regularPlayers: [Player] {
        players.filter { !$0.isLibero }
    }
}
