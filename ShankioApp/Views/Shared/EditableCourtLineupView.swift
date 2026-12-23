import SwiftUI
import ShankioCore

struct EditableCourtLineupView: View {
    let team: Team
    @Binding var slots: [UUID?]
    var servesFirst: Bool

    var body: some View {
        VStack(spacing: 10) {
            HStack {
                Text(team.name)
                    .font(.title3.weight(.semibold))
                Spacer()
                if servesFirst {
                    Text("FIRST SERVER")
                        .font(.caption.weight(.bold))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(ShankioTheme.amber, in: Capsule())
                        .foregroundStyle(.black)
                }
            }

            Text("NET")
                .font(.caption2.weight(.semibold))
                .foregroundStyle(ShankioTheme.textSecondary)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 4)
                .background(Color.white.opacity(0.06), in: Capsule())

            VStack(spacing: 8) {
                HStack(spacing: 8) {
                    zoneCell(4)
                    zoneCell(3)
                    zoneCell(2)
                }
                HStack(spacing: 8) {
                    zoneCell(5)
                    zoneCell(6)
                    zoneCell(1)
                }
            }
            .padding(10)
            .background(ShankioTheme.surfaceRaised, in: RoundedRectangle(cornerRadius: 16))
            .overlay(
                RoundedRectangle(cornerRadius: 16)
                    .stroke(servesFirst ? ShankioTheme.amber.opacity(0.6) : Color.white.opacity(0.08), lineWidth: servesFirst ? 2 : 1)
            )
        }
    }

    private func zoneCell(_ zone: Int) -> some View {
        let index = zone - 1
        let selection = slots[index]
        let player = selection.flatMap { team.player(id: $0) }
        let isServer = servesFirst && zone == 1

        return Menu {
            ForEach(availablePlayers(zoneIndex: index)) { candidate in
                Button(candidate.shortLabel) {
                    assign(candidate.id, to: index)
                }
            }
            if selection != nil {
                Button("Clear zone", role: .destructive) {
                    slots[index] = nil
                }
            }
        } label: {
            VStack(spacing: 6) {
                Text(CourtZone.roman(zone))
                    .font(.caption.weight(.bold))
                    .foregroundStyle(isServer ? ShankioTheme.amber : ShankioTheme.textSecondary)
                LineupJerseyView(
                    jerseyNumber: player?.jerseyNumber,
                    name: player?.displayName ?? "",
                    highlighted: isServer
                )
                if player == nil {
                    Text("Tap")
                        .font(.caption2)
                        .foregroundStyle(ShankioTheme.textSecondary)
                }
            }
            .frame(maxWidth: .infinity, minHeight: 128)
            .padding(.vertical, 8)
            .background(isServer ? ShankioTheme.amber.opacity(0.16) : Color.white.opacity(0.04), in: RoundedRectangle(cornerRadius: 12))
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(isServer ? ShankioTheme.amber : Color.white.opacity(0.12), lineWidth: isServer ? 2 : 1)
            )
        }
        .accessibilityLabel("Zone \(CourtZone.roman(zone)), \(player?.shortLabel ?? "empty")")
    }

    private func availablePlayers(zoneIndex: Int) -> [Player] {
        let taken = Set(slots.enumerated().compactMap { idx, id in idx == zoneIndex ? nil : id })
        return team.regularPlayers.filter { !taken.contains($0.id) }
    }

    private func assign(_ playerID: UUID, to index: Int) {
        var updated = slots
        if let duplicateIndex = updated.indices.first(where: { $0 != index && updated[$0] == playerID }) {
            updated[duplicateIndex] = updated[index]
        }
        updated[index] = playerID
        slots = updated
    }
}
