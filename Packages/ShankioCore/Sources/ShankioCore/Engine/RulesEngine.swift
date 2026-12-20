import Foundation

public enum RulesEngine {
    public static func isDecidingSet(preset: RulePreset, setIndex: Int) -> Bool {
        setIndex == preset.maxSets
    }

    public static func pointTarget(preset: RulePreset, setIndex: Int) -> Int {
        preset.pointTarget(isDecidingSet: isDecidingSet(preset: preset, setIndex: setIndex))
    }

    public static func isSetWon(home: Int, away: Int, target: Int) -> TeamSide? {
        if home >= target && home - away >= 2 { return .home }
        if away >= target && away - home >= 2 { return .away }
        return nil
    }

    public static func validateLineup(
        _ lineup: RotationLineup,
        team: Team,
        preset: RulePreset
    ) -> RuleError? {
        let ids = lineup.slots
        if Set(ids).count != 6 {
            return .invalidLineup("Each zone must have a unique player.")
        }
        for id in ids {
            guard let player = team.player(id: id) else {
                return .invalidLineup("Lineup contains a player who is not on the roster.")
            }
            if player.isLibero && !preset.liberoServingAllowed {
                // Liberos may start on court only as replacements; starting six should be regulars
                // unless libero serving is enabled and they occupy zone 1. Keep starting six regular.
                return .invalidLineup("Liberos cannot be named in the starting six.")
            }
            if player.isLibero && preset.liberoServingAllowed && lineup.zone(of: id) != 1 {
                return .invalidLineup("A serving libero may only start in zone 1.")
            }
        }
        return nil
    }

    public static func designatedLiberos(for team: Team, preset: RulePreset) -> [UUID] {
        guard preset.usesLibero else { return [] }
        return Array(team.liberos.prefix(preset.maxLiberos).map(\.id))
    }

    public static func sideChangeAfterRally(state: MatchState, set: SetState) -> SideChangePrompt? {
        let preset = state.config.preset
        let deciding = isDecidingSet(preset: preset, setIndex: set.index)
        guard deciding else { return nil }

        if preset.discipline == .indoor {
            if !set.indoorEightPrompted && (set.scoreHome >= 8 || set.scoreAway >= 8) {
                return SideChangePrompt(
                    reason: .indoorDecidingEight,
                    message: "Deciding set: change sides — a team has reached 8 points."
                )
            }
        } else {
            let total = set.totalPoints
            let threshold = (total / 5) * 5
            if threshold > 0 && threshold > set.lastBeachSideChangeTotal {
                return SideChangePrompt(
                    reason: .beachDecidingMultipleOfFive,
                    message: "Deciding set: change sides at \(threshold) total points."
                )
            }
        }
        return nil
    }

    public static func betweenSetsPrompt() -> SideChangePrompt {
        SideChangePrompt(
            reason: .betweenSets,
            message: "Set complete. Teams change sides before the next set."
        )
    }

    public static func canSubstitute(
        state: MatchState,
        team: TeamSide,
        playerOut: UUID,
        playerIn: UUID
    ) -> RuleError? {
        guard state.phase == .inPlay, let set = state.currentSet, !set.isComplete else {
            return .setNotInPlay
        }
        let preset = state.config.preset
        if set.subsUsed(for: team) >= preset.substitutionsPerSet {
            return .substitutionLimitReached
        }
        let roster = state.config.team(team)
        guard let outPlayer = roster.player(id: playerOut), let inPlayer = roster.player(id: playerIn) else {
            return .illegalSubstitution("Both players must be on the team roster.")
        }
        if outPlayer.isLibero || inPlayer.isLibero {
            return .illegalSubstitution("Use the libero tracker for libero replacements.")
        }
        let lineup = set.lineup(for: team)
        guard lineup.contains(playerOut) else {
            return .illegalSubstitution("The outgoing player is not on the court.")
        }
        if lineup.contains(playerIn) {
            return .illegalSubstitution("The incoming player is already on the court.")
        }
        if set.libero(for: team).onCourtLibero == playerIn {
            return .illegalSubstitution("The incoming player is already on the court.")
        }

        let pairs = set.pairs(for: team)
        if let pairForOut = pairs.first(where: { $0.substituteId == playerOut || $0.starterId == playerOut }) {
            if pairForOut.substituteId == playerOut {
                if playerIn != pairForOut.starterId {
                    return .illegalSubstitution("A substitute must be replaced by the starter they came in for.")
                }
            } else if pairForOut.starterId == playerOut {
                if playerIn != pairForOut.substituteId {
                    return .illegalSubstitution("A starter must be replaced by the paired substitute.")
                }
            }
        } else {
            // New pair: incoming player must not already be paired to someone else.
            if pairs.contains(where: { $0.substituteId == playerIn || $0.starterId == playerIn }) {
                return .illegalSubstitution("That substitute is already paired with another starter.")
            }
        }
        return nil
    }

    public static func canLiberoReplace(
        state: MatchState,
        team: TeamSide,
        playerOut: UUID,
        playerIn: UUID
    ) -> RuleError? {
        guard state.phase == .inPlay, let set = state.currentSet, !set.isComplete else {
            return .setNotInPlay
        }
        let preset = state.config.preset
        guard preset.usesLibero else {
            return .illegalLibero("This rule preset does not use a libero.")
        }
        let roster = state.config.team(team)
        guard let outPlayer = roster.player(id: playerOut), let inPlayer = roster.player(id: playerIn) else {
            return .illegalLibero("Both players must be on the team roster.")
        }
        var libero = set.libero(for: team)
        if libero.designated.isEmpty {
            libero.designated = designatedLiberos(for: roster, preset: preset)
        }
        let lineup = set.lineup(for: team)

        if let last = libero.lastSwapRallyCount, last == set.rallyCount {
            return .illegalLibero("A rally must be completed between libero replacements.")
        }

        let outIsLibero = libero.designated.contains(playerOut) || outPlayer.isLibero
        let inIsLibero = libero.designated.contains(playerIn) || inPlayer.isLibero

        if outIsLibero && inIsLibero {
            return .illegalLibero("Only one libero may be on court; complete a rally before exchanging liberos.")
        }

        if inIsLibero {
            guard libero.designated.contains(playerIn) else {
                return .illegalLibero("Incoming player is not a designated libero.")
            }
            if libero.onCourtLibero != nil {
                return .illegalLibero("A libero is already on the court.")
            }
            guard let zone = lineup.zone(of: playerOut) else {
                return .illegalLibero("The outgoing player is not on the court.")
            }
            if !RotationLineup.isBackRow(zone) {
                return .illegalLibero("A libero may only replace a back-row player.")
            }
            if outPlayer.isLibero {
                return .illegalLibero("A libero cannot replace another libero this way.")
            }
            return nil
        }

        if outIsLibero {
            guard libero.onCourtLibero == playerOut else {
                return .illegalLibero("That libero is not on the court.")
            }
            guard playerIn == libero.coveredPlayer else {
                return .illegalLibero("The libero must be replaced by the regular player they covered.")
            }
            return nil
        }

        return .illegalLibero("Libero replacements must involve a designated libero.")
    }

    public static func expectedServer(state: MatchState) -> UUID? {
        guard let set = state.currentSet else { return nil }
        return set.lineup(for: set.servingTeam).server
    }

    public static func serverWarnings(
        state: MatchState,
        confirmedServer: UUID?
    ) -> [RuleWarning] {
        guard let expected = expectedServer(state: state) else { return [] }
        var warnings: [RuleWarning] = []
        if let confirmedServer, confirmedServer != expected {
            warnings.append(.wrongServer(expected: expected, attempted: confirmedServer))
        }
        if let set = state.currentSet {
            let serverPlayer = state.config.player(id: expected)
            if serverPlayer?.isLibero == true && !state.config.preset.liberoServingAllowed {
                warnings.append(.wrongServer(expected: expected, attempted: expected))
            }
            _ = set
        }
        return warnings
    }
}
