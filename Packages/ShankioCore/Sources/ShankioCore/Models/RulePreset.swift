import Foundation

public struct RulePreset: Codable, Hashable, Sendable, Identifiable {
    public var id: String
    public var name: String
    public var discipline: Discipline
    public var setsToWin: Int
    public var pointsPerSet: Int
    public var decidingSetPoints: Int
    public var substitutionsPerSet: Int
    public var timeoutsPerSetPerTeam: Int
    public var liberoServingAllowed: Bool
    public var maxLiberos: Int
    public var usesLibero: Bool

    public init(
        id: String,
        name: String,
        discipline: Discipline,
        setsToWin: Int,
        pointsPerSet: Int,
        decidingSetPoints: Int,
        substitutionsPerSet: Int,
        timeoutsPerSetPerTeam: Int = 2,
        liberoServingAllowed: Bool = false,
        maxLiberos: Int = 2,
        usesLibero: Bool = true
    ) {
        self.id = id
        self.name = name
        self.discipline = discipline
        self.setsToWin = setsToWin
        self.pointsPerSet = pointsPerSet
        self.decidingSetPoints = decidingSetPoints
        self.substitutionsPerSet = substitutionsPerSet
        self.timeoutsPerSetPerTeam = timeoutsPerSetPerTeam
        self.liberoServingAllowed = liberoServingAllowed
        self.maxLiberos = maxLiberos
        self.usesLibero = usesLibero
    }

    public var maxSets: Int { setsToWin * 2 - 1 }

    public func pointTarget(isDecidingSet: Bool) -> Int {
        isDecidingSet ? decidingSetPoints : pointsPerSet
    }

    public static let fivbIndoorBO5_6Subs = RulePreset(
        id: "fivb.indoor.bo5.6subs",
        name: "FIVB Indoor · Best of 5 · 6 subs",
        discipline: .indoor,
        setsToWin: 3,
        pointsPerSet: 25,
        decidingSetPoints: 15,
        substitutionsPerSet: 6
    )

    public static let fivbIndoorBO5_8Subs = RulePreset(
        id: "fivb.indoor.bo5.8subs",
        name: "FIVB Indoor · Best of 5 · 8 subs (2026 test)",
        discipline: .indoor,
        setsToWin: 3,
        pointsPerSet: 25,
        decidingSetPoints: 15,
        substitutionsPerSet: 8
    )

    public static let fivbIndoorBO3 = RulePreset(
        id: "fivb.indoor.bo3.6subs",
        name: "FIVB Indoor · Best of 3 · 6 subs",
        discipline: .indoor,
        setsToWin: 2,
        pointsPerSet: 25,
        decidingSetPoints: 15,
        substitutionsPerSet: 6
    )

    public static let fivbBeachBO3 = RulePreset(
        id: "fivb.beach.bo3",
        name: "FIVB Beach · Best of 3",
        discipline: .beach,
        setsToWin: 2,
        pointsPerSet: 21,
        decidingSetPoints: 15,
        substitutionsPerSet: 0,
        usesLibero: false
    )

    public static let builtIn: [RulePreset] = [
        .fivbIndoorBO5_6Subs,
        .fivbIndoorBO5_8Subs,
        .fivbIndoorBO3,
        .fivbBeachBO3
    ]
}
