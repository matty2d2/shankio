import Foundation
@testable import ShankioCore

enum TestSupport {
    static func makeSession(preset: RulePreset = .fivbIndoorBO5_6Subs) -> MatchSession {
        let config = MatchConfig(
            home: MatchFactory.placeholderTeam(name: "Home", code: "HOM", colorHex: "3B82F6", startingJersey: 1),
            away: MatchFactory.placeholderTeam(name: "Away", code: "AWY", colorHex: "EF4444", startingJersey: 1),
            preset: preset
        )
        return MatchSession(config: config)
    }

    static func startDefaultSet(_ session: MatchSession, firstServer: TeamSide = .home) {
        let result = session.startSet(
            lineupHome: MatchFactory.startingLineup(for: session.config.home),
            lineupAway: MatchFactory.startingLineup(for: session.config.away),
            firstServer: firstServer
        )
        precondition(result.applied, "Failed to start set: \(result.errors)")
    }

    static func win(_ session: MatchSession, _ team: TeamSide, rallies: Int) {
        for _ in 0..<rallies {
            let result = session.awardRally(to: team, ignoreWarnings: true)
            precondition(result.applied, "Rally failed: \(result.errors) \(result.warnings)")
        }
    }
}
