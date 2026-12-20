import Foundation
import SwiftData
import ShankioCore

@Model
final class SavedMatch {
    var id: UUID
    var createdAt: Date
    var updatedAt: Date
    var homeName: String
    var awayName: String
    var presetName: String
    var isComplete: Bool
    var configJSON: Data
    var eventsJSON: Data

    init(
        id: UUID,
        createdAt: Date,
        updatedAt: Date,
        homeName: String,
        awayName: String,
        presetName: String,
        isComplete: Bool,
        configJSON: Data,
        eventsJSON: Data
    ) {
        self.id = id
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.homeName = homeName
        self.awayName = awayName
        self.presetName = presetName
        self.isComplete = isComplete
        self.configJSON = configJSON
        self.eventsJSON = eventsJSON
    }

    func decodedConfig() throws -> MatchConfig {
        try JSONDecoder().decode(MatchConfig.self, from: configJSON)
    }

    func decodedEvents() throws -> [MatchEvent] {
        try JSONDecoder().decode([MatchEvent].self, from: eventsJSON)
    }

    func apply(config: MatchConfig, events: [MatchEvent], state: MatchState) throws {
        let encoder = JSONEncoder()
        configJSON = try encoder.encode(config)
        eventsJSON = try encoder.encode(events)
        homeName = config.home.name
        awayName = config.away.name
        presetName = config.preset.name
        isComplete = state.phase == .complete
        updatedAt = Date()
    }

    static func make(config: MatchConfig, events: [MatchEvent], state: MatchState) throws -> SavedMatch {
        let encoder = JSONEncoder()
        return SavedMatch(
            id: config.id,
            createdAt: config.createdAt,
            updatedAt: Date(),
            homeName: config.home.name,
            awayName: config.away.name,
            presetName: config.preset.name,
            isComplete: state.phase == .complete,
            configJSON: try encoder.encode(config),
            eventsJSON: try encoder.encode(events)
        )
    }
}
