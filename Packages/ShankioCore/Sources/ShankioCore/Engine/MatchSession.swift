import Foundation

public struct UndoTimingImpact: Equatable, Sendable {
    public var revertedSetStart: Int?
    public var revertedSetEnd: Int?

    public init(revertedSetStart: Int? = nil, revertedSetEnd: Int? = nil) {
        self.revertedSetStart = revertedSetStart
        self.revertedSetEnd = revertedSetEnd
    }
}

public final class MatchSession {
    public private(set) var config: MatchConfig
    public private(set) var events: [MatchEvent]
    public private(set) var state: MatchState

    public init(config: MatchConfig, events: [MatchEvent] = []) {
        self.config = config
        self.events = []
        self.state = MatchState(config: config)
        if events.isEmpty {
            self.events = [MatchEvent(payload: .matchConfigured)]
        } else {
            replay(events)
        }
    }

    public var resolvedTeamASide: TeamSide {
        config.resolvedTeamASide(from: events)
    }

    public func designation(for side: TeamSide) -> String {
        side == resolvedTeamASide ? "A" : "B"
    }

    public var canUndo: Bool {
        events.contains { event in
            switch event.payload {
            case .matchConfigured:
                return false
            default:
                return true
            }
        }
    }

    @discardableResult
    public func startSet(
        lineupHome: RotationLineup,
        lineupAway: RotationLineup,
        firstServer: TeamSide,
        homeCourtSide: CourtSide? = nil,
        timestamp: Date = Date()
    ) -> ApplyResult {
        if state.phase == .complete {
            return .blocked(errors: [.matchComplete])
        }
        if state.phase == .inPlay {
            return .blocked(errors: [.invalidLineup("Finish or undo the current set before starting another.")])
        }
        if let error = RulesEngine.validateLineup(lineupHome, team: config.home, preset: config.preset) {
            return .blocked(errors: [error])
        }
        if let error = RulesEngine.validateLineup(lineupAway, team: config.away, preset: config.preset) {
            return .blocked(errors: [error])
        }

        let event = MatchEvent(
            timestamp: timestamp,
            payload: .setStarted(
                setIndex: state.nextSetIndex,
                lineupHome: lineupHome,
                lineupAway: lineupAway,
                firstServer: firstServer,
                homeCourtSide: homeCourtSide ?? state.suggestedHomeCourtSide
            )
        )
        appendAndApply(event)
        return .success()
    }

    public func previewRally(to team: TeamSide, confirmedServer: UUID?) -> ApplyResult {
        guard state.phase == .inPlay, let set = state.currentSet, !set.isComplete else {
            return .blocked(errors: [state.phase == .complete ? .matchComplete : .setNotInPlay])
        }
        let warnings = RulesEngine.serverWarnings(state: state, confirmedServer: confirmedServer)
        if !warnings.isEmpty {
            return ApplyResult(applied: false, warnings: warnings)
        }
        _ = team
        return .success()
    }

    @discardableResult
    public func awardRally(
        to team: TeamSide,
        confirmedServer: UUID? = nil,
        ignoreWarnings: Bool = false,
        timestamp: Date = Date()
    ) -> ApplyResult {
        guard state.phase == .inPlay, let set = state.currentSet, !set.isComplete else {
            return .blocked(errors: [state.phase == .complete ? .matchComplete : .setNotInPlay])
        }
        let warnings = RulesEngine.serverWarnings(state: state, confirmedServer: confirmedServer)
        if !warnings.isEmpty && !ignoreWarnings {
            return ApplyResult(applied: false, warnings: warnings)
        }

        let wasSideOut = team != set.servingTeam
        let homeScore = set.scoreHome + (team == .home ? 1 : 0)
        let awayScore = set.scoreAway + (team == .away ? 1 : 0)
        appendAndApply(
            MatchEvent(
                timestamp: timestamp,
                payload: .rallyWon(
                    team: team,
                    serverPlayerId: confirmedServer,
                    wasSideOut: wasSideOut,
                    homeScore: homeScore,
                    awayScore: awayScore,
                    sideOutScore: wasSideOut ? set.score(for: set.servingTeam) : nil
                )
            )
        )
        return finishRallySideEffects(timestamp: timestamp, warnings: warnings)
    }

    @discardableResult
    public func overrideScore(home: Int, away: Int, reason: String, timestamp: Date = Date()) -> ApplyResult {
        guard state.phase == .inPlay, state.currentSet?.isComplete == false else {
            return .blocked(errors: [.setNotInPlay])
        }
        guard home >= 0, away >= 0 else {
            return .blocked(errors: [.invalidScoreOverride])
        }
        appendAndApply(
            MatchEvent(timestamp: timestamp, payload: .scoreOverride(home: home, away: away, reason: reason))
        )
        return finishRallySideEffects(timestamp: timestamp, warnings: [])
    }

    @discardableResult
    public func substitute(
        team: TeamSide,
        playerOut: UUID,
        playerIn: UUID,
        newCaptainId: UUID? = nil,
        timestamp: Date = Date()
    ) -> ApplyResult {
        if let error = RulesEngine.canSubstitute(state: state, team: team, playerOut: playerOut, playerIn: playerIn) {
            return .blocked(errors: [error])
        }
        let slot = state.currentSet!.lineup(for: team).slots.firstIndex(of: playerOut)!
        let captainAfterSub = resolvedCaptain(team: team, playerOut: playerOut, playerIn: playerIn, requested: newCaptainId)
        if let error = captainError(team: team, playerOut: playerOut, playerIn: playerIn, captainId: captainAfterSub) {
            return .blocked(errors: [error])
        }
        appendAndApply(
            MatchEvent(
                timestamp: timestamp,
                payload: .substitution(
                    team: team,
                    playerOut: playerOut,
                    playerIn: playerIn,
                    slotIndex: slot,
                    newCaptainId: needsGameCaptainDesignation(team: team, playerOut: playerOut, playerIn: playerIn) ? captainAfterSub : nil
                )
            )
        )
        return .success()
    }

    @discardableResult
    public func liberoReplace(
        team: TeamSide,
        playerOut: UUID,
        playerIn: UUID,
        timestamp: Date = Date()
    ) -> ApplyResult {
        if let error = RulesEngine.canLiberoReplace(state: state, team: team, playerOut: playerOut, playerIn: playerIn) {
            return .blocked(errors: [error])
        }
        let slot = state.currentSet!.lineup(for: team).slots.firstIndex(of: playerOut)!
        appendAndApply(
            MatchEvent(
                timestamp: timestamp,
                payload: .liberoReplace(team: team, playerOut: playerOut, playerIn: playerIn, slotIndex: slot)
            )
        )
        return .success()
    }

    @discardableResult
    public func callTimeout(team: TeamSide, timestamp: Date = Date()) -> ApplyResult {
        guard state.phase == .inPlay, let set = state.currentSet, !set.isComplete else {
            return .blocked(errors: [.setNotInPlay])
        }
        if set.timeoutsUsed(for: team) >= config.preset.timeoutsPerSetPerTeam {
            return .blocked(errors: [.timeoutLimitReached])
        }
        let requesting = set.score(for: team)
        let opponent = set.score(for: team.opponent)
        appendAndApply(
            MatchEvent(
                timestamp: timestamp,
                payload: .timeout(team: team, requestingScore: requesting, opponentScore: opponent)
            )
        )
        return .success()
    }

    @discardableResult
    public func issueSanction(
        team: TeamSide,
        card: CardType,
        target: SanctionTarget,
        timestamp: Date = Date()
    ) -> ApplyResult {
        guard state.phase == .inPlay, let set = state.currentSet, !set.isComplete else {
            return .blocked(errors: [.setNotInPlay])
        }
        if case .player(let id) = target, config.team(team).player(id: id) == nil {
            return .blocked(errors: [.illegalSanction("Player is not on that team's roster.")])
        }

        var awarded: TeamSide?
        if card == .red {
            awarded = team.opponent
        }

        let awardedSide = awarded
        let homeScore = set.scoreHome + (awardedSide == .home ? 1 : 0)
        let awayScore = set.scoreAway + (awardedSide == .away ? 1 : 0)
        let wasSideOut = awardedSide.map { $0 != set.servingTeam } ?? false
        appendAndApply(
            MatchEvent(
                timestamp: timestamp,
                payload: .sanction(
                    team: team,
                    card: card,
                    target: target,
                    awardedPointTo: awarded,
                    homeScore: awardedSide == nil ? set.scoreHome : homeScore,
                    awayScore: awardedSide == nil ? set.scoreAway : awayScore,
                    sideOutScore: wasSideOut ? set.score(for: set.servingTeam) : nil
                )
            )
        )

        var warnings: [RuleWarning] = []
        if card == .expulsion || card == .disqualification, case .player(let id) = target {
            if set.lineup(for: team).contains(id) || state.currentSet?.lineup(for: team).contains(id) == true {
                warnings.append(.playerExpelledMustBeSubstituted(player: id))
            }
        }

        if card == .red {
            return finishRallySideEffects(timestamp: timestamp, warnings: warnings)
        }
        return .success(warnings: warnings)
    }

    @discardableResult
    public func acknowledgeSideChange(timestamp: Date = Date()) -> ApplyResult {
        guard let prompt = state.pendingSideChange else {
            return .success()
        }
        appendAndApply(
            MatchEvent(timestamp: timestamp, payload: .sideChangeAcknowledged(reason: prompt.reason))
        )
        return .success()
    }

    public var undoTimingImpact: UndoTimingImpact? {
        guard let remaining = eventsRemainingAfterUndo() else { return nil }
        let startedBefore = setIndexes(in: events, started: true)
        let completedBefore = setIndexes(in: events, started: false)
        let startedAfter = setIndexes(in: remaining, started: true)
        let completedAfter = setIndexes(in: remaining, started: false)
        let revertedStarts = startedBefore.subtracting(startedAfter)
        let revertedEnds = completedBefore.subtracting(completedAfter)
        guard !revertedStarts.isEmpty || !revertedEnds.isEmpty else { return nil }
        return UndoTimingImpact(
            revertedSetStart: revertedStarts.max(),
            revertedSetEnd: revertedEnds.max()
        )
    }

    @discardableResult
    public func undo() -> ApplyResult {
        guard let remaining = eventsRemainingAfterUndo() else {
            return .blocked(errors: [.nothingToUndo])
        }

        // If we undid a setStarted, also fine. Rebuild from remaining.
        replay(remaining)
        return .success()
    }

    private func eventsRemainingAfterUndo() -> [MatchEvent]? {
        guard let last = events.last, last.payload != .matchConfigured else {
            return nil
        }

        var remaining = events
        while let tail = remaining.last, isDerived(tail) {
            remaining.removeLast()
        }
        if remaining.last?.payload != .matchConfigured {
            remaining.removeLast()
        }
        while let tail = remaining.last, isDerived(tail) {
            remaining.removeLast()
        }
        return remaining
    }

    private func setIndexes(in source: [MatchEvent], started: Bool) -> Set<Int> {
        var indexes: Set<Int> = []
        var currentSet: Int?
        for event in source {
            switch event.payload {
            case let .setStarted(setIndex, _, _, _, _):
                currentSet = setIndex
                if started { indexes.insert(setIndex) }
            case .setCompleted:
                if !started, let currentSet {
                    indexes.insert(currentSet)
                }
            default:
                break
            }
        }
        return indexes
    }

    @discardableResult
    public func deleteCorrectableEvent(id: UUID) -> ApplyResult {
        guard let event = events.first(where: { $0.id == id }) else {
            return .blocked(errors: [.eventNotDeletable("That log entry is no longer available.")])
        }
        switch event.payload {
        case .timeout, .substitution, .sanction:
            break
        default:
            return .blocked(errors: [.eventNotDeletable("Only substitutions, timeouts, and sanctions can be deleted.")])
        }

        let snapshot = events
        let remaining = events.filter { $0.id != id }
        replayRebuildingDerived(remaining)
        if state.sets.dropLast().contains(where: { !$0.isComplete }) {
            replay(snapshot)
            return .blocked(errors: [.eventNotDeletable("That entry cannot be deleted without changing a completed set.")])
        }
        return .success()
    }

    public func rebuild(from events: [MatchEvent]) {
        replay(events)
    }

    public func updateRemarks(_ remarks: String) {
        config.remarks = ScoresheetRemarks.clamped(remarks)
    }

    public func setOfficialSignature(_ role: OfficialApprovalRole, png: Data?) {
        config.officials.setSignaturePNG(png, for: role)
    }

    public func completeOfficialSignOff() {
        config.officialsSignedOff = true
    }

    public func reopenOfficialSignOff() {
        config.officialsSignedOff = false
    }

    // MARK: - Internals

    private func finishRallySideEffects(timestamp: Date, warnings: [RuleWarning]) -> ApplyResult {
        var collected = warnings
        var prompts: [SideChangePrompt] = []

        settleLiberoPositions()
        refreshGameCaptains()

        if let set = state.currentSet, !set.isComplete {
            if let prompt = RulesEngine.sideChangeAfterRally(state: state, set: set) {
                prompts.append(prompt)
                state.pendingSideChange = prompt
            }
            collected.append(contentsOf: liberoFrontRowWarnings())
        }

        if let set = state.currentSet, !set.isComplete {
            let target = RulesEngine.pointTarget(preset: config.preset, setIndex: set.index)
            if let winner = RulesEngine.isSetWon(home: set.scoreHome, away: set.scoreAway, target: target) {
                appendAndApply(
                    MatchEvent(
                        timestamp: timestamp,
                        payload: .setCompleted(winner: winner, homeScore: set.scoreHome, awayScore: set.scoreAway)
                    )
                )
                if let matchWinner = state.winner {
                    appendAndApply(
                        MatchEvent(timestamp: timestamp, payload: .matchCompleted(winner: matchWinner))
                    )
                } else {
                    let prompt = RulesEngine.betweenSetsPrompt()
                    state.pendingSideChange = prompt
                    prompts.append(prompt)
                }
            }
        }

        return .success(warnings: collected, prompts: prompts)
    }

    private func isDerived(_ event: MatchEvent) -> Bool {
        switch event.payload {
        case .setCompleted, .matchCompleted:
            return true
        default:
            return false
        }
    }

    private func settleLiberoPositions() {
        guard var set = state.currentSet else { return }
        for team in TeamSide.allCases {
            var libero = set.libero(for: team)
            guard let onCourt = libero.onCourtLibero, let covered = libero.coveredPlayer else { continue }
            var lineup = set.lineup(for: team)
            guard let zone = lineup.zone(of: onCourt) else { continue }
            let servingLiberoAllowed = config.preset.liberoServingAllowed && zone == 1
            if RotationLineup.frontRowZones.contains(zone) && !servingLiberoAllowed {
                _ = lineup.replace(playerOut: onCourt, playerIn: covered)
                set.setLineup(lineup, for: team)
                libero.onCourtLibero = nil
                libero.coveredPlayer = nil
                libero.lastSwapRallyCount = set.rallyCount
                set.setLibero(libero, for: team)
            }
        }
        replaceCurrentSet(set)
    }

    private func liberoFrontRowWarnings() -> [RuleWarning] {
        guard let set = state.currentSet else { return [] }
        var warnings: [RuleWarning] = []
        for team in TeamSide.allCases {
            if let libero = set.libero(for: team).onCourtLibero,
               let zone = set.lineup(for: team).zone(of: libero),
               RotationLineup.frontRowZones.contains(zone) {
                warnings.append(.liberoMustLeaveFrontRow(team: team))
            }
        }
        return warnings
    }

    private func appendAndApply(_ event: MatchEvent) {
        events.append(event)
        apply(event)
    }

    private func replay(_ source: [MatchEvent]) {
        events = []
        state = MatchState(config: config)
        let toReplay = source.isEmpty ? [MatchEvent(payload: .matchConfigured)] : source
        for event in toReplay {
            events.append(event)
            apply(event)
        }
        if events.isEmpty {
            events = [MatchEvent(payload: .matchConfigured)]
        }
        restorePendingPrompts()
    }

    private func replayRebuildingDerived(_ source: [MatchEvent]) {
        events = []
        state = MatchState(config: config)
        let toReplay = source.filter { !isDerived($0) }
        let eventsToReplay = toReplay.isEmpty ? [MatchEvent(payload: .matchConfigured)] : toReplay
        for event in eventsToReplay {
            events.append(event)
            apply(event)
            if shouldRebuildCompletion(after: event) {
                appendCompletionIfNeeded(timestamp: event.timestamp)
            }
        }
        if events.isEmpty {
            events = [MatchEvent(payload: .matchConfigured)]
        }
        restorePendingPrompts()
    }

    private func shouldRebuildCompletion(after event: MatchEvent) -> Bool {
        switch event.payload {
        case .rallyWon, .scoreOverride:
            return true
        case .sanction(_, let card, _, _, _, _, _):
            return card == .red
        default:
            return false
        }
    }

    private func appendCompletionIfNeeded(timestamp: Date) {
        guard let set = state.currentSet, !set.isComplete else { return }
        let target = RulesEngine.pointTarget(preset: config.preset, setIndex: set.index)
        guard let winner = RulesEngine.isSetWon(home: set.scoreHome, away: set.scoreAway, target: target) else { return }
        appendAndApply(
            MatchEvent(
                timestamp: timestamp,
                payload: .setCompleted(winner: winner, homeScore: set.scoreHome, awayScore: set.scoreAway)
            )
        )
        if let matchWinner = state.winner {
            appendAndApply(MatchEvent(timestamp: timestamp, payload: .matchCompleted(winner: matchWinner)))
        } else {
            state.pendingSideChange = RulesEngine.betweenSetsPrompt()
        }
    }

    private func restorePendingPrompts() {
        if state.phase == .complete {
            state.pendingSideChange = nil
            return
        }
        if state.phase == .setBreak {
            state.pendingSideChange = RulesEngine.betweenSetsPrompt()
            return
        }
        if state.phase == .inPlay, let set = state.currentSet, !set.isComplete {
            state.pendingSideChange = RulesEngine.sideChangeAfterRally(state: state, set: set)
        }
    }

    private func apply(_ event: MatchEvent) {
        switch event.payload {
        case .matchConfigured:
            state = MatchState(config: config)

        case let .setStarted(setIndex, lineupHome, lineupAway, firstServer, homeCourtSide):
            let set = SetState(
                index: setIndex,
                lineupHome: lineupHome,
                lineupAway: lineupAway,
                servingTeam: firstServer,
                homeCourtSide: homeCourtSide,
                designatedLiberosHome: RulesEngine.designatedLiberos(for: config.home, preset: config.preset),
                designatedLiberosAway: RulesEngine.designatedLiberos(for: config.away, preset: config.preset)
            )
            state.sets.append(set)
            state.phase = .inPlay
            state.pendingSideChange = nil
            state.nextSetIndex = setIndex + 1
            refreshGameCaptains()

        case let .rallyWon(team, _, wasSideOut, _, _, _):
            applyPoint(to: team, rotateIfSideOut: wasSideOut)
            settleLiberoPositions()
            refreshGameCaptains()

        case let .scoreOverride(home, away, _):
            guard var set = state.currentSet else { return }
            set.scoreHome = home
            set.scoreAway = away
            set.scoreWasOverridden = true
            replaceCurrentSet(set)

        case let .substitution(team, playerOut, playerIn, slotIndex, newCaptainId):
            applySubstitution(team: team, playerOut: playerOut, playerIn: playerIn, slotIndex: slotIndex, newCaptainId: newCaptainId)

        case let .liberoReplace(team, playerOut, playerIn, slotIndex):
            applyLiberoReplace(team: team, playerOut: playerOut, playerIn: playerIn, slotIndex: slotIndex)

        case let .timeout(team, requestingScore, opponentScore):
            guard var set = state.currentSet else { return }
            set.setTimeoutsUsed(set.timeoutsUsed(for: team) + 1, for: team)
            set.timeouts.append(
                TimeoutRecord(
                    team: team,
                    requestingScore: requestingScore,
                    opponentScore: opponentScore,
                    timestamp: event.timestamp
                )
            )
            replaceCurrentSet(set)

        case let .sanction(team, card, target, awardedPointTo, _, _, _):
            guard let set = state.currentSet else { return }
            state.sanctions.append(
                SanctionRecord(
                    team: team,
                    card: card,
                    target: target,
                    timestamp: event.timestamp,
                    setIndex: set.index,
                    homeScore: set.scoreHome,
                    awayScore: set.scoreAway
                )
            )
            if card == .red, let awardedPointTo {
                let wasSideOut = awardedPointTo != set.servingTeam
                applyPoint(to: awardedPointTo, rotateIfSideOut: wasSideOut)
                settleLiberoPositions()
                refreshGameCaptains()
            }

        case let .sideChangeAcknowledged(reason):
            if var set = state.currentSet, state.phase == .inPlay {
                set.homeCourtSide = set.homeCourtSide.opposite
                switch reason {
                case .indoorDecidingEight:
                    set.indoorEightPrompted = true
                case .beachDecidingMultipleOfFive:
                    set.lastBeachSideChangeTotal = (set.totalPoints / 5) * 5
                case .betweenSets:
                    break
                }
                replaceCurrentSet(set)
            }
            state.pendingSideChange = nil

        case let .setCompleted(winner, _, _):
            guard var set = state.currentSet else { return }
            set.isComplete = true
            set.winner = winner
            replaceCurrentSet(set)
            if winner == .home {
                state.setsWonHome += 1
            } else {
                state.setsWonAway += 1
            }
            state.suggestedFirstServer = state.suggestedFirstServer.opponent
            state.suggestedHomeCourtSide = set.homeCourtSide.opposite
            state.phase = state.winner == nil ? .setBreak : .complete

        case .matchCompleted:
            state.phase = .complete
            state.pendingSideChange = nil
        }
    }

    private func applyPoint(to team: TeamSide, rotateIfSideOut: Bool) {
        guard var set = state.currentSet else { return }
        set.setScore(set.score(for: team) + 1, for: team)
        set.rallyCount += 1
        if rotateIfSideOut {
            var lineup = set.lineup(for: team)
            lineup.rotateClockwise()
            set.setLineup(lineup, for: team)
            set.servingTeam = team
        }
        replaceCurrentSet(set)
    }

    private func applySubstitution(team: TeamSide, playerOut: UUID, playerIn: UUID, slotIndex: Int, newCaptainId: UUID?) {
        guard var set = state.currentSet else { return }
        var lineup = set.lineup(for: team)
        lineup.slots[slotIndex] = playerIn
        set.setLineup(lineup, for: team)
        set.setSubsUsed(set.subsUsed(for: team) + 1, for: team)

        var pairs = set.pairs(for: team)
        if let index = pairs.firstIndex(where: { $0.starterId == playerOut || $0.substituteId == playerOut }) {
            pairs[index].starterOnCourt = (playerIn == pairs[index].starterId)
        } else {
            pairs.append(SubstitutionPair(starterId: playerOut, substituteId: playerIn, starterOnCourt: false))
        }
        set.setPairs(pairs, for: team)
        replaceCurrentSet(set)
        refreshGameCaptain(for: team, preferred: newCaptainId ?? playerIn)
    }

    private func resolvedCaptain(team: TeamSide, playerOut: UUID, playerIn: UUID, requested: UUID?) -> UUID? {
        guard needsGameCaptainDesignation(team: team, playerOut: playerOut, playerIn: playerIn) else { return nil }
        return requested ?? playerIn
    }

    private func captainError(team: TeamSide, playerOut: UUID, playerIn: UUID, captainId: UUID?) -> RuleError? {
        guard needsGameCaptainDesignation(team: team, playerOut: playerOut, playerIn: playerIn) else { return nil }
        guard let captainId, let set = state.currentSet else {
            return .illegalSubstitution("Designate a game captain for the player coming off.")
        }
        var onCourt = Set(set.lineup(for: team).slots)
        onCourt.remove(playerOut)
        onCourt.insert(playerIn)
        guard onCourt.contains(captainId) else {
            return .illegalSubstitution("The game captain must be on court after the substitution.")
        }
        if config.player(id: captainId)?.isLibero == true {
            return .illegalSubstitution("A libero cannot be game captain.")
        }
        return nil
    }

    private func needsGameCaptainDesignation(team: TeamSide, playerOut: UUID, playerIn: UUID) -> Bool {
        guard let set = state.currentSet else { return false }
        var onCourt = Set(set.lineup(for: team).slots)
        onCourt.remove(playerOut)
        onCourt.insert(playerIn)
        if let teamCaptain = config.team(team).staff.captainId, onCourt.contains(teamCaptain) {
            return false
        }
        return playerOut == state.captain(for: team)
    }

    private func refreshGameCaptains() {
        refreshGameCaptain(for: .home, preferred: nil)
        refreshGameCaptain(for: .away, preferred: nil)
    }

    private func refreshGameCaptain(for team: TeamSide, preferred: UUID?) {
        guard let set = state.currentSet else {
            state.setCaptain(config.team(team).staff.captainId, for: team)
            return
        }
        let onCourt = set.lineup(for: team).slots
        if let teamCaptain = config.team(team).staff.captainId,
           onCourt.contains(teamCaptain),
           config.player(id: teamCaptain)?.isLibero != true {
            state.setCaptain(teamCaptain, for: team)
            return
        }
        if let preferred, onCourt.contains(preferred), config.player(id: preferred)?.isLibero != true {
            state.setCaptain(preferred, for: team)
            return
        }
        if let current = state.captain(for: team),
           onCourt.contains(current),
           config.player(id: current)?.isLibero != true {
            return
        }
        let fallback = onCourt.first { config.player(id: $0)?.isLibero != true }
        state.setCaptain(fallback, for: team)
    }

    private func applyLiberoReplace(team: TeamSide, playerOut: UUID, playerIn: UUID, slotIndex: Int) {
        guard var set = state.currentSet else { return }
        var lineup = set.lineup(for: team)
        lineup.slots[slotIndex] = playerIn
        set.setLineup(lineup, for: team)

        var libero = set.libero(for: team)
        let inIsLibero = libero.designated.contains(playerIn) || config.player(id: playerIn)?.isLibero == true
        if inIsLibero {
            libero.onCourtLibero = playerIn
            libero.coveredPlayer = playerOut
        } else {
            libero.onCourtLibero = nil
            libero.coveredPlayer = nil
        }
        libero.lastSwapRallyCount = set.rallyCount
        set.setLibero(libero, for: team)
        replaceCurrentSet(set)
        refreshGameCaptain(for: team, preferred: nil)
    }

    private func replaceCurrentSet(_ set: SetState) {
        guard !state.sets.isEmpty else { return }
        state.sets[state.sets.count - 1] = set
    }
}
