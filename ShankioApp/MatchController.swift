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
    var toast: String?
    var pendingServerConfirmation: TeamSide?
    var pendingUndoConfirmation: UndoTimingImpact?
    var confirmedServer: UUID?

    private var modelContext: ModelContext?
    private var savedMatch: SavedMatch?
    private var toastDismissTask: Task<Void, Never>?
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

    func forgetIfLoaded(_ saved: SavedMatch) {
        guard savedMatch?.id == saved.id else { return }
        session = nil
        savedMatch = nil
        lastResult = nil
        banner = nil
        toast = nil
        pendingServerConfirmation = nil
        confirmedServer = nil
    }

    func load(_ saved: SavedMatch) {
        do {
            let config = try saved.decodedConfig()
            let events = try saved.decodedEvents()
            session = MatchSession(config: config, events: events)
            savedMatch = saved
            banner = nil
            refreshObservation()
            publishMirror()
        } catch {
            session = nil
            savedMatch = nil
            banner = "Could not open saved match."
        }
    }

    func startSet(
        lineupHome: RotationLineup,
        lineupAway: RotationLineup,
        firstServer: TeamSide,
        homeCourtSide: CourtSide? = nil
    ) {
        guard let session else { return }
        lastResult = session.startSet(
            lineupHome: lineupHome,
            lineupAway: lineupAway,
            firstServer: firstServer,
            homeCourtSide: homeCourtSide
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

    func requestUndo() {
        guard let session else { return }
        if let impact = session.undoTimingImpact {
            pendingUndoConfirmation = impact
            return
        }
        undo()
    }

    func confirmPendingUndo() {
        pendingUndoConfirmation = nil
        undo()
    }

    func undo() {
        guard let session else { return }
        let undone = lastUndoableEvent(in: session)
        lastResult = session.undo()
        if session.state.phase != .complete {
            session.reopenOfficialSignOff()
        }
        handle(lastResult)
        if lastResult?.applied == true, let undone {
            let detail = actionDescription(undone.payload, config: session.config)
            showToast("Undid \(detail.prefix(1).lowercased())\(detail.dropFirst())")
        }
    }

    var pendingUndoMessage: String {
        guard let impact = pendingUndoConfirmation else { return "" }
        if let start = impact.revertedSetStart, let end = impact.revertedSetEnd {
            return "This will undo the start of set \(start) and the end of set \(end), which changes the start and end times on the scoresheet."
        }
        if let start = impact.revertedSetStart {
            return "This will undo the start of set \(start), which changes the start time on the scoresheet."
        }
        if let end = impact.revertedSetEnd {
            return "This will undo the end of set \(end), which changes the end time on the scoresheet."
        }
        return "This will change the set times on the scoresheet."
    }

    func updateRemarks(_ remarks: String) {
        guard let session else { return }
        session.updateRemarks(remarks)
        refreshObservation()
        persist()
    }

    func setOfficialSignature(_ role: OfficialApprovalRole, png: Data?) {
        guard let session else { return }
        session.setOfficialSignature(role, png: png)
        refreshObservation()
        persist()
    }

    func completeOfficialSignOff() {
        guard let session else { return }
        session.completeOfficialSignOff()
        refreshObservation()
        persist()
    }

    func deleteLogEvent(_ id: UUID) {
        guard let session else { return }
        let deleted = session.events.first { $0.id == id }
        lastResult = session.deleteCorrectableEvent(id: id)
        handle(lastResult)
        if lastResult?.applied == true, let deleted {
            let detail = actionDescription(deleted.payload, config: session.config)
            showToast("Deleted \(detail.prefix(1).lowercased())\(detail.dropFirst())")
        }
    }

    func substitute(team: TeamSide, playerOut: UUID, playerIn: UUID, newCaptainId: UUID? = nil) {
        guard let session else { return }
        let result = session.substitute(team: team, playerOut: playerOut, playerIn: playerIn, newCaptainId: newCaptainId)
        handle(result)
        toastIfApplied(result, session: session)
    }

    func liberoReplace(team: TeamSide, playerOut: UUID, playerIn: UUID) {
        guard let session else { return }
        handle(session.liberoReplace(team: team, playerOut: playerOut, playerIn: playerIn))
    }

    func timeout(_ team: TeamSide) {
        guard let session else { return }
        let result = session.callTimeout(team: team)
        handle(result)
        toastIfApplied(result, session: session)
    }

    func sanction(team: TeamSide, card: CardType, target: SanctionTarget) {
        guard let session else { return }
        let result = session.issueSanction(team: team, card: card, target: target)
        handle(result)
        toastIfApplied(result, session: session)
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

    private func toastIfApplied(_ result: ApplyResult, session: MatchSession) {
        guard result.applied, let event = lastUndoableEvent(in: session) else { return }
        showToast(actionDescription(event.payload, config: session.config))
    }

    private func showToast(_ message: String) {
        toast = message
        toastDismissTask?.cancel()
        toastDismissTask = Task { @MainActor in
            try? await Task.sleep(for: .seconds(4))
            guard !Task.isCancelled else { return }
            toast = nil
        }
    }

    private func lastUndoableEvent(in session: MatchSession) -> MatchEvent? {
        session.events.reversed().first { event in
            switch event.payload {
            case .matchConfigured, .setCompleted, .matchCompleted:
                return false
            default:
                return true
            }
        }
    }

    private func actionDescription(_ payload: MatchEvent.Payload, config: MatchConfig) -> String {
        switch payload {
        case let .timeout(team, requestingScore, opponentScore):
            return "Timeout for \(config.team(team).name) at \(requestingScore):\(opponentScore)"
        case let .substitution(team, playerOut, playerIn, _, newCaptainId):
            let outgoing = config.player(id: playerOut)?.shortLabel ?? "player"
            let incoming = config.player(id: playerIn)?.shortLabel ?? "player"
            var text = "Substitution for \(config.team(team).name): \(outgoing) off, \(incoming) on"
            if let newCaptainId, let captain = config.player(id: newCaptainId)?.shortLabel {
                text += ", game captain \(captain)"
            }
            return text
        case let .sanction(team, card, target, awarded, _, _, _):
            let targetLabel: String
            if case .player(let id) = target {
                targetLabel = config.player(id: id)?.shortLabel ?? "player"
            } else {
                targetLabel = target.staffTitle ?? "staff"
            }
            var text = "\(card.rawValue.capitalized) card for \(config.team(team).name) · \(targetLabel)"
            if let awarded {
                text += " · point to \(config.team(awarded).name)"
            }
            return text
        case let .rallyWon(team, _, _, homeScore, awayScore, _):
            return "Point for \(config.team(team).name) (\(homeScore)–\(awayScore))"
        case let .liberoReplace(team, playerOut, playerIn, _):
            let outgoing = config.player(id: playerOut)?.shortLabel ?? "player"
            let incoming = config.player(id: playerIn)?.shortLabel ?? "player"
            return "Libero change for \(config.team(team).name): \(outgoing) → \(incoming)"
        case let .setStarted(setIndex, _, _, _, _):
            return "Start of set \(setIndex)"
        case let .sideChangeAcknowledged(reason):
            return "Side change (\(reason.rawValue))"
        case let .scoreOverride(home, away, _):
            return "Score override \(home)–\(away)"
        case .matchConfigured, .setCompleted, .matchCompleted:
            return "Last action"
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
        case .eventNotDeletable(let message): return message
        }
    }
}
