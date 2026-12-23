import SwiftUI
import ShankioCore

struct CourtDiagramView: View {
    let team: Team
    let lineup: RotationLineup
    let serving: Bool
    let liberoId: UUID?
    var compact: Bool = false
    var showsJersey: Bool = false
    var captainId: UUID? = nil
    var onPlayerTap: ((UUID) -> Void)? = nil

    var body: some View {
        VStack(spacing: 8) {
            HStack(spacing: 8) {
                Text(team.name)
                    .font(compact ? .headline : .title3.weight(.semibold))
                    .lineLimit(1)
                if serving {
                    Text("SERVING")
                        .font(.caption.weight(.bold))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(ShankioTheme.amber, in: Capsule())
                        .foregroundStyle(.black)
                }
            }
            VStack(spacing: 6) {
                HStack(spacing: 6) {
                    zoneCell(4)
                    zoneCell(3)
                    zoneCell(2)
                }
                HStack(spacing: 6) {
                    zoneCell(5)
                    zoneCell(6)
                    zoneCell(1)
                }
            }
            .padding(8)
            .background(ShankioTheme.surfaceRaised, in: RoundedRectangle(cornerRadius: 14))
            .overlay(
                RoundedRectangle(cornerRadius: 14)
                    .stroke(serving ? ShankioTheme.amber : Color.white.opacity(0.08), lineWidth: serving ? 2 : 1)
            )
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("\(team.name) rotation")
    }

    private func zoneCell(_ zone: Int) -> some View {
        let playerId = lineup.player(inZone: zone)
        let player = team.player(id: playerId)
        let isServer = serving && zone == 1
        let isLibero = playerId == liberoId || player?.isLibero == true
        let isCaptain = playerId == captainId
        let cell = VStack(spacing: 4) {
            Text(CourtZone.roman(zone))
                .font(.caption.weight(.bold))
                .foregroundStyle(ShankioTheme.textSecondary)
            if showsJersey {
                LineupJerseyView(
                    jerseyNumber: player?.jerseyNumber,
                    name: player?.displayName ?? "",
                    highlighted: isServer,
                    width: compact ? 58 : 72,
                    height: compact ? 58 : 72
                )
            } else {
                Text(player.map { "\($0.jerseyNumber)" } ?? "–")
                    .font(compact ? .title3.bold() : .title.bold())
            }
            if isLibero {
                Text("L")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(ShankioTheme.amber)
            }
        }
        .frame(maxWidth: .infinity, minHeight: showsJersey ? (compact ? 96 : 112) : (compact ? 56 : 72))
        .background(isServer ? ShankioTheme.amber.opacity(0.25) : Color.white.opacity(0.04), in: RoundedRectangle(cornerRadius: 10))
        .overlay(
            RoundedRectangle(cornerRadius: 10)
                .stroke(isServer ? ShankioTheme.amber : Color.clear, lineWidth: 2)
        )
        .overlay(alignment: .topTrailing) {
            if isCaptain {
                CaptainMarkView()
                    .padding(.top, 8)
                    .padding(.trailing, 8)
            }
        }
        .accessibilityLabel("Zone \(CourtZone.roman(zone)), number \(player?.jerseyNumber ?? 0)\(isServer ? ", serving" : "")\(isCaptain ? ", game captain" : "")")

        return Group {
            if let onPlayerTap, !isLibero {
                Button {
                    onPlayerTap(playerId)
                } label: {
                    cell
                }
                .buttonStyle(.plain)
                .accessibilityHint("Opens substitution for this player")
            } else {
                cell
            }
        }
    }
}

struct CaptainMarkView: View {
    var body: some View {
        Text("C")
            .font(.system(size: 10, weight: .bold))
            .foregroundStyle(.white)
            .frame(width: 16, height: 16)
            .overlay(
                Circle()
                    .stroke(Color.white, lineWidth: 1.2)
            )
            .accessibilityHidden(true)
    }
}
