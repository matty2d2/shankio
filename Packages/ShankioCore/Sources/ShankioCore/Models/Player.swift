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
    public var colorHex: String
    public var players: [Player]

    public init(
        id: UUID = UUID(),
        name: String,
        colorHex: String,
        players: [Player]
    ) {
        self.id = id
        self.name = name
        self.colorHex = colorHex
        self.players = players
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
