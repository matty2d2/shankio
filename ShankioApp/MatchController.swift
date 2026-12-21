import Foundation
import SwiftData
import SwiftUI
import ShankioCore

enum AppMode: String, CaseIterable, Identifiable {
    case scorekeeper
    case courtside

    var id: String { rawValue }

    var title: String {
        switch self {
        case .scorekeeper: return "Scorekeeper"
        case .courtside: return "Courtside"
        }
    }

    var subtitle: String {
        switch self {
        case .scorekeeper:
            return "Full iPad sheet: lineups, subs, libero, cards, log"
        case .courtside:
            return "Live scoring, server, undo, side-change alerts"
        }
    }
}

@Observable
final class MatchController {
    var session: MatchSession?
    var lastResult: ApplyResult?
    var banner: String?
    var pendingServerConfirmation: TeamSide?
    var confirmedServer: UUID?

    private var modelContext: ModelContext?
    private var savedMatch: SavedMatch?
    private let mirror: ScoreboardMirroring = NoOpScoreboardMirror()

    var state: MatchState? { session?.state }
    var config: MatchConfig? { session?.config }

    func attach(context: ModelContext) {
        modelContext = context
    }

    func startNewMatch(config: MatchConfig) {
        let session = MatchSession(config: config)
        self.session = session
        refreshObservation()
        persist()
        publishMirror()
    }

    func load(_ saved: SavedMatch) {
        do {
            let config = try saved.decodedConfig()
            let events = try saved.decodedEvents()
            session = MatchSession(config: config, events: events)
            savedMatch = saved
            refreshObservation()
            publishMirror()
        } catch {
            banner = "Could not open saved match."
        }
    }

    func startSet(
        lineupHome: RotationLineup,
        lineupAway: RotationLineup,
        firstServer: TeamSide
    ) {
        guard let session else { return }
        lastResult = session.startSet(
            lineupHome: lineupHome,
            lineupAway: lineupAway,
            firstServer: firstServer
        )
        handle(lastResult)
    }

    func startCourtsideSetIfNeeded() {
        guard let session else { return }
        if session.state.phase == .awaitingLineup {
            startCourtsideSet()
        }
    }

    func continueCourtsideAfterSideChange() {
        guard let session, session.state.phase == .setBreak else { return }
        if session.state.pendingSideChange != nil {
            _ = session.acknowledgeSideChange()
        }
        startCourtsideSet()
    }

    private func startCourtsideSet() {
        guard let session else { return }
        let home = MatchFactory.startingLineup(for: session.config.home)
        let away = MatchFactory.startingLineup(for: session.config.away)
        lastResult = session.startSet(
            lineupHome: home,
            lineupAway: away,
            firstServer: session.state.suggestedFirstServer
        )
        handle(lastResult)
    }

    func awardPoint(to team: TeamSide, ignoreWarnings: Bool = false) {
        guard let session else { return }
        let result = session.awardRally(
            to: team,
            confirmedServer: confirmedServer,
            ignoreWarnings: ignoreWarnings
        )
        if !result.applied && !result.warnings.isEmpty {
            pendingServerConfirmation = team
            lastResult = result
            banner = warningText(result.warnings)
            return
        }
        confirmedServer = nil
        handle(result)
        if session.state.phase == .setBreak || session.state.phase == .complete {
            // keep banner from side-change / completion
        }
    }

    func confirmPendingRally() {
        guard let team = pendingServerConfirmation else { return }
        pendingServerConfirmation = nil
        awardPoint(to: team, ignoreWarnings: true)
    }

    func undo() {
        guard let session else { return }
        lastResult = session.undo()
        handle(lastResult)
    }

    func overrideScore(home: Int, away: Int, reason: String) {
        guard let session else { return }
        handle(session.overrideScore(home: home, away: away, reason: reason))
    }

    func substitute(team: TeamSide, playerOut: UUID, playerIn: UUID) {
        guard let session else { return }
        handle(session.substitute(team: team, playerOut: playerOut, playerIn: playerIn))
    }

    func liberoReplace(team: TeamSide, playerOut: UUID, playerIn: UUID) {
        guard let session else { return }
        handle(session.liberoReplace(team: team, playerOut: playerOut, playerIn: playerIn))
    }

    func timeout(_ team: TeamSide) {
        guard let session else { return }
        handle(session.callTimeout(team: team))
    }

    func sanction(team: TeamSide, card: CardType, target: SanctionTarget) {
        guard let session else { return }
        handle(session.issueSanction(team: team, card: card, target: target))
    }

    func acknowledgeSideChange() {
        guard let session else { return }
        handle(session.acknowledgeSideChange())
    }

    func csv() -> String {
        guard let session else { return "" }
        return ScoresheetExporter.csv(config: session.config, events: session.events)
    }

    func plainText() -> String {
        guard let session else { return "" }
        return ScoresheetExporter.plainTextScoresheet(config: session.config, events: session.events)
    }

    private func refreshObservation() {
        guard let current = session else { return }
        session = current
    }

    private func handle(_ result: ApplyResult?) {
        lastResult = result
        refreshObservation()
        if result?.applied == true {
            pendingServerConfirmation = nil
        }
        if let error = result?.errors.first {
            banner = errorText(error)
        } else if let warning = result?.warnings.first {
            banner = warningText([warning])
        } else if let prompt = result?.prompts.first ?? session?.state.pendingSideChange {
            banner = prompt.message
        } else if session?.state.phase == .complete, let winner = session?.state.winner, let config = session?.config {
            banner = "\(config.team(winner).name) wins the match"
        } else {
            banner = nil
        }
        persist()
        publishMirror()
    }

    private func persist() {
        guard let session, let modelContext else { return }
        do {
            if let savedMatch {
                try savedMatch.apply(config: session.config, events: session.events, state: session.state)
            } else {
                let created = try SavedMatch.make(config: session.config, events: session.events, state: session.state)
                modelContext.insert(created)
                savedMatch = created
            }
            try modelContext.save()
        } catch {
            banner = "Could not save match locally."
        }
    }

    private func publishMirror() {
        guard let session, let set = session.state.currentSet else { return }
        mirror.publish(
            homeName: session.config.home.name,
            awayName: session.config.away.name,
            homeScore: set.scoreHome,
            awayScore: set.scoreAway,
            serving: set.servingTeam
        )
        if session.state.phase == .complete {
            mirror.end()
        }
    }

    private func warningText(_ warnings: [RuleWarning]) -> String {
        guard let warning = warnings.first, let config = session?.config else { return "Check the rally." }
        switch warning {
        case let .wrongServer(expected, attempted):
            let expectedLabel = config.player(id: expected)?.shortLabel ?? "expected server"
            let attemptedLabel = config.player(id: attempted)?.shortLabel ?? "selected server"
            return "Wrong server: \(attemptedLabel) is serving, expected \(expectedLabel)."
        case .liberoMustLeaveFrontRow:
            return "Libero must leave the front row."
        case let .playerExpelledMustBeSubstituted(player):
            return "\(config.player(id: player)?.shortLabel ?? "Player") must be substituted."
        }
    }

    private func errorText(_ error: RuleError) -> String {
        switch error {
        case .matchComplete: return "The match is complete."
        case .setNotInPlay: return "Start the set before scoring."
        case .awaitingLineup: return "Enter the starting lineup."
        case .invalidLineup(let message): return message
        case .substitutionLimitReached: return "Substitution limit reached for this set."
        case .illegalSubstitution(let message): return message
        case .illegalLibero(let message): return message
        case .timeoutLimitReached: return "No time-outs remaining this set."
        case .illegalSanction(let message): return message
        case .nothingToUndo: return "Nothing to undo."
        case .invalidScoreOverride: return "Scores must be zero or higher."
        }
    }
}
