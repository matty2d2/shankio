import Foundation

/// Six rotational slots. Index 0 is zone 1 (server / right back).
/// Court layout from the team's perspective facing the net:
/// ```
///        NET
///   4    3    2
///   5    6    1
/// ```
public struct RotationLineup: Codable, Equatable, Sendable, Hashable {
    public var slots: [UUID]

    public init(slots: [UUID]) {
        precondition(slots.count == 6, "A lineup must contain exactly six rotational slots")
        self.slots = slots
    }

    public init(zone1: UUID, zone2: UUID, zone3: UUID, zone4: UUID, zone5: UUID, zone6: UUID) {
        self.slots = [zone1, zone2, zone3, zone4, zone5, zone6]
    }

    public var server: UUID { slots[0] }

    public func player(inZone zone: Int) -> UUID {
        slots[zone - 1]
    }

    public func zone(of player: UUID) -> Int? {
        slots.firstIndex(of: player).map { $0 + 1 }
    }

    public func contains(_ player: UUID) -> Bool {
        slots.contains(player)
    }

    /// Clockwise rotation: 2→1, 3→2, 4→3, 5→4, 6→5, 1→6.
    public mutating func rotateClockwise() {
        let zone1 = slots[0]
        slots[0] = slots[1]
        slots[1] = slots[2]
        slots[2] = slots[3]
        slots[3] = slots[4]
        slots[4] = slots[5]
        slots[5] = zone1
    }

    public mutating func replace(playerOut: UUID, playerIn: UUID) -> Bool {
        guard let index = slots.firstIndex(of: playerOut) else { return false }
        slots[index] = playerIn
        return true
    }

    public static let backRowZones: Set<Int> = [1, 5, 6]
    public static let frontRowZones: Set<Int> = [2, 3, 4]

    public static func isBackRow(_ zone: Int) -> Bool {
        backRowZones.contains(zone)
    }
}
