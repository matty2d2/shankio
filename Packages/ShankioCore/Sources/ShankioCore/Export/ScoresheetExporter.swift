import Foundation

public struct ScoresheetRow: Equatable, Sendable, Identifiable {
    public var id: UUID
    public var timestamp: Date
    public var setIndex: Int
    public var eventType: String
    public var team: String
    public var homeScore: Int
    public var awayScore: Int
    public var detail: String

    public var isDeletable: Bool {
        eventType == "substitution" || eventType == "timeout" || eventType == "sanction"
    }
}

public enum ScoresheetExporter {
    public static func rows(config: MatchConfig, events: [MatchEvent]) -> [ScoresheetRow] {
        let session = MatchSession(config: config, events: events)
        var output: [ScoresheetRow] = []
        var prefix: [MatchEvent] = []

        for event in session.events {
            prefix.append(event)
            let replay = MatchSession(config: config, events: prefix)
            let set = replay.state.currentSet
            let setIndex = set?.index ?? max(replay.state.nextSetIndex - 1, 0)
            let homeScore = set?.scoreHome ?? 0
            let awayScore = set?.scoreAway ?? 0

            switch event.payload {
            case .matchConfigured:
                output.append(row(event, setIndex, "matchConfigured", "", homeScore, awayScore, "\(config.home.name) vs \(config.away.name)"))
            case let .setStarted(index, _, _, firstServer, homeCourtSide):
                output.append(row(event, index, "setStarted", firstServer.rawValue, 0, 0, "First server \(teamName(config, firstServer)); home court \(homeCourtSide.rawValue)"))
            case let .rallyWon(team, serverPlayerId, wasSideOut, _, _, sideOutScore):
                let server = serverPlayerId.flatMap { config.player(id: $0)?.shortLabel } ?? "—"
                let sideOut = wasSideOut ? "sideout score \(sideOutScore.map(String.init) ?? "\(team == .home ? awayScore : homeScore)")" : "sideout false"
                output.append(row(event, setIndex, "rallyWon", team.rawValue, homeScore, awayScore, "Point \(teamName(config, team)); server \(server); \(sideOut)"))
            case let .scoreOverride(home, away, reason):
                output.append(row(event, setIndex, "scoreOverride", "", home, away, reason))
            case let .substitution(team, playerOut, playerIn, slotIndex, _):
                output.append(row(event, setIndex, "substitution", team.rawValue, homeScore, awayScore, "\(label(config, playerOut)) → \(label(config, playerIn)) slot \(slotIndex + 1)"))
            case let .liberoReplace(team, playerOut, playerIn, slotIndex):
                output.append(row(event, setIndex, "liberoReplace", team.rawValue, homeScore, awayScore, "\(label(config, playerOut)) → \(label(config, playerIn)) slot \(slotIndex + 1)"))
            case let .timeout(team, requestingScore, opponentScore):
                output.append(row(event, setIndex, "timeout", team.rawValue, homeScore, awayScore, "\(requestingScore):\(opponentScore)"))
            case let .sanction(team, card, target, awarded, _, _, _):
                let targetLabel = sanctionTargetLabel(target, config: config)
                let award = awarded.map { " point to \(teamName(config, $0))" } ?? ""
                output.append(row(event, setIndex, "sanction", team.rawValue, homeScore, awayScore, "\(card.rawValue) \(targetLabel)\(award)"))
            case let .sideChangeAcknowledged(reason):
                output.append(row(event, setIndex, "sideChange", "", homeScore, awayScore, reason.rawValue))
            case let .setCompleted(winner, home, away):
                output.append(row(event, setIndex, "setCompleted", winner.rawValue, home, away, "Set \(setIndex) to \(teamName(config, winner))"))
            case let .matchCompleted(winner):
                output.append(row(event, setIndex, "matchCompleted", winner.rawValue, homeScore, awayScore, "Winner \(teamName(config, winner))"))
            }
        }
        return output
    }

    public static func csv(config: MatchConfig, events: [MatchEvent]) -> String {
        let formatter = ISO8601DateFormatter()
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        let configJSON = (try? String(data: encoder.encode(config), encoding: .utf8)) ?? "{}"
        var lines = ["timestamp,set,event,team,homeScore,awayScore,detail,payloadJSON,configJSON"]
        let session = MatchSession(config: config, events: events)
        var prefix: [MatchEvent] = []
        for event in session.events {
            prefix.append(event)
            let replay = MatchSession(config: config, events: prefix)
            let set = replay.state.currentSet
            let setIndex = set?.index ?? max(replay.state.nextSetIndex - 1, 0)
            let homeScore = set?.scoreHome ?? 0
            let awayScore = set?.scoreAway ?? 0
            let payloadJSON = (try? String(data: encoder.encode(event.payload), encoding: .utf8)) ?? "{}"
            let detail = detailText(for: event, config: config)
            let team = teamField(for: event)
            let type = eventType(for: event)
            let configField = event.payload == .matchConfigured ? configJSON : ""
            lines.append([
                formatter.string(from: event.timestamp),
                "\(setIndex)",
                type,
                team,
                "\(homeScore)",
                "\(awayScore)",
                csvEscape(detail),
                csvEscape(payloadJSON),
                csvEscape(configField)
            ].joined(separator: ","))
        }
        return lines.joined(separator: "\n")
    }

    private static func csvEscape(_ value: String) -> String {
        "\"\(value.replacingOccurrences(of: "\"", with: "\"\""))\""
    }

    private static func eventType(for event: MatchEvent) -> String {
        switch event.payload {
        case .matchConfigured: return "matchConfigured"
        case .setStarted: return "setStarted"
        case .rallyWon: return "rallyWon"
        case .scoreOverride: return "scoreOverride"
        case .substitution: return "substitution"
        case .liberoReplace: return "liberoReplace"
        case .timeout: return "timeout"
        case .sanction: return "sanction"
        case .sideChangeAcknowledged: return "sideChange"
        case .setCompleted: return "setCompleted"
        case .matchCompleted: return "matchCompleted"
        }
    }

    private static func teamField(for event: MatchEvent) -> String {
        switch event.payload {
        case .rallyWon(let team, _, _, _, _, _), .substitution(let team, _, _, _, _), .liberoReplace(let team, _, _, _),
             .timeout(let team, _, _), .sanction(let team, _, _, _, _, _, _), .setCompleted(let team, _, _),
             .matchCompleted(let team):
            return team.rawValue
        case .setStarted(_, _, _, let firstServer, _):
            return firstServer.rawValue
        default:
            return ""
        }
    }

    private static func detailText(for event: MatchEvent, config: MatchConfig) -> String {
        switch event.payload {
        case .matchConfigured:
            return "\(config.home.name) vs \(config.away.name)"
        case let .setStarted(index, _, _, firstServer, homeCourtSide):
            return "Set \(index) first server \(teamName(config, firstServer)); home court \(homeCourtSide.rawValue)"
        case let .rallyWon(team, serverPlayerId, wasSideOut, homeScore, awayScore, sideOutScore):
            let server = serverPlayerId.flatMap { config.player(id: $0)?.shortLabel } ?? "—"
            if wasSideOut {
                let score = sideOutScore ?? (team == .home ? awayScore : homeScore)
                return "Point \(teamName(config, team)); server \(server); sideout score \(score)"
            }
            return "Point \(teamName(config, team)); server \(server); sideout false"
        case let .scoreOverride(home, away, reason):
            return "Override \(home)-\(away) \(reason)"
        case let .substitution(team, playerOut, playerIn, slotIndex, _):
            return "\(label(config, playerOut)) → \(label(config, playerIn)) slot \(slotIndex + 1) \(team.rawValue)"
        case let .liberoReplace(_, playerOut, playerIn, slotIndex):
            return "Libero \(label(config, playerOut)) → \(label(config, playerIn)) slot \(slotIndex + 1)"
        case let .timeout(_, requestingScore, opponentScore):
            return "\(requestingScore):\(opponentScore)"
        case let .sanction(_, card, target, awarded, _, _, sideOutScore):
            let targetLabel = sanctionTargetLabel(target, config: config)
            let award = awarded.map { " point to \(teamName(config, $0))" } ?? ""
            let sideOut = sideOutScore.map { " sideout score \($0)" } ?? ""
            return "\(card.rawValue) \(targetLabel)\(award)\(sideOut)"
        case let .sideChangeAcknowledged(reason):
            return reason.rawValue
        case let .setCompleted(winner, home, away):
            return "Set to \(teamName(config, winner)) \(home)-\(away)"
        case let .matchCompleted(winner):
            return "Winner \(teamName(config, winner))"
        }
    }

    public static func plainTextScoresheet(config: MatchConfig, events: [MatchEvent]) -> String {
        let session = MatchSession(config: config, events: events)
        var lines: [String] = []
        lines.append("SHANKIO MATCH SCORESHEET")
        lines.append("\(config.home.name) vs \(config.away.name)")
        lines.append(config.preset.name)
        lines.append("Sets: \(session.state.setsWonHome)–\(session.state.setsWonAway)")
        lines.append("")
        for set in session.state.sets {
            let winner = set.winner.map { teamName(config, $0) } ?? "in progress"
            lines.append("Set \(set.index): \(set.scoreHome)–\(set.scoreAway) (\(winner))")
            if set.scoreWasOverridden {
                lines.append("  Score override recorded")
            }
            for timeout in set.timeouts {
                lines.append("  Timeout \(teamName(config, timeout.team)) @ \(timeout.scoresheetLabel)")
            }
        }
        if !session.state.sanctions.isEmpty {
            lines.append("")
            lines.append("Sanctions")
            for sanction in session.state.sanctions {
                lines.append("  Set \(sanction.setIndex) \(sanction.card.rawValue) \(teamName(config, sanction.team))")
            }
        }
        lines.append("")
        lines.append("Event log")
        for row in rows(config: config, events: events) {
            lines.append("S\(row.setIndex) \(row.eventType) \(row.homeScore)-\(row.awayScore) \(row.detail)")
        }
        return lines.joined(separator: "\n")
    }

    private static func row(
        _ event: MatchEvent,
        _ setIndex: Int,
        _ type: String,
        _ team: String,
        _ home: Int,
        _ away: Int,
        _ detail: String
    ) -> ScoresheetRow {
        ScoresheetRow(
            id: event.id,
            timestamp: event.timestamp,
            setIndex: setIndex,
            eventType: type,
            team: team,
            homeScore: home,
            awayScore: away,
            detail: detail
        )
    }

    private static func teamName(_ config: MatchConfig, _ side: TeamSide) -> String {
        config.team(side).name
    }

    private static func label(_ config: MatchConfig, _ id: UUID) -> String {
        config.player(id: id)?.shortLabel ?? id.uuidString
    }

    private static func sanctionTargetLabel(_ target: SanctionTarget, config: MatchConfig) -> String {
        if case .player(let id) = target {
            return label(config, id)
        }
        if case .bench = target {
            return "bench"
        }
        return target.staffTitle ?? "staff"
    }
}

public enum MatchFactory {
    public static func placeholderTeam(name: String, code: String? = nil, colorHex: String, startingJersey: Int) -> Team {
        var players: [Player] = (0..<6).map { offset in
            Player(jerseyNumber: startingJersey + offset, displayName: "Player \(startingJersey + offset)")
        }
        players.append(Player(jerseyNumber: startingJersey + 10, displayName: "Libero 1", isLibero: true))
        players.append(Player(jerseyNumber: startingJersey + 11, displayName: "Libero 2", isLibero: true))
        players.append(Player(jerseyNumber: startingJersey + 6, displayName: "Sub \(startingJersey + 6)"))
        players.append(Player(jerseyNumber: startingJersey + 7, displayName: "Sub \(startingJersey + 7)"))
        return Team(name: name, code: code ?? name, colorHex: colorHex, players: players)
    }

    public static func startingLineup(for team: Team) -> RotationLineup {
        let regulars = Array(team.regularPlayers.prefix(6))
        precondition(regulars.count == 6)
        return RotationLineup(slots: regulars.map(\.id))
    }

    public static func sampleIndoorMatch() -> MatchConfig {
        MatchConfig(
            home: placeholderTeam(name: "Home", code: "HOM", colorHex: "3B82F6", startingJersey: 1),
            away: placeholderTeam(name: "Away", code: "AWY", colorHex: "EF4444", startingJersey: 1),
            preset: .fivbIndoorBO5_6Subs
        )
    }
}

/// Optional courtside mirroring. Live Activity ships behind this protocol.
public protocol ScoreboardMirroring: Sendable {
    func publish(homeName: String, awayName: String, homeScore: Int, awayScore: Int, serving: TeamSide)
    func end()
}

public struct NoOpScoreboardMirror: ScoreboardMirroring {
    public init() {}
    public func publish(homeName: String, awayName: String, homeScore: Int, awayScore: Int, serving: TeamSide) {}
    public func end() {}
}
