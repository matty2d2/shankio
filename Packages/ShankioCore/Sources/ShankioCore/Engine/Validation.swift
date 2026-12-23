import Foundation

public enum RuleWarning: Equatable, Sendable, Hashable {
    case wrongServer(expected: UUID, attempted: UUID)
    case liberoMustLeaveFrontRow(team: TeamSide)
    case playerExpelledMustBeSubstituted(player: UUID)
}

public enum RuleError: Equatable, Sendable, Hashable, Error {
    case matchComplete
    case setNotInPlay
    case awaitingLineup
    case invalidLineup(String)
    case substitutionLimitReached
    case illegalSubstitution(String)
    case illegalLibero(String)
    case timeoutLimitReached
    case illegalSanction(String)
    case nothingToUndo
    case invalidScoreOverride
    case eventNotDeletable(String)
}

public struct ApplyResult: Equatable, Sendable {
    public var applied: Bool
    public var warnings: [RuleWarning]
    public var errors: [RuleError]
    public var prompts: [SideChangePrompt]

    public init(
        applied: Bool,
        warnings: [RuleWarning] = [],
        errors: [RuleError] = [],
        prompts: [SideChangePrompt] = []
    ) {
        self.applied = applied
        self.warnings = warnings
        self.errors = errors
        self.prompts = prompts
    }

    public static func success(
        warnings: [RuleWarning] = [],
        prompts: [SideChangePrompt] = []
    ) -> ApplyResult {
        ApplyResult(applied: true, warnings: warnings, prompts: prompts)
    }

    public static func blocked(
        warnings: [RuleWarning] = [],
        errors: [RuleError]
    ) -> ApplyResult {
        ApplyResult(applied: false, warnings: warnings, errors: errors)
    }
}
