import SwiftUI
import ShankioCore

struct SubstitutionSheet: View {
    @Bindable var controller: MatchController
    var initialTeam: TeamSide = .home
    @Environment(\.dismiss) private var dismiss
    @State private var team: TeamSide
    @State private var playerOut: UUID?
    @State private var playerIn: UUID?

    init(controller: MatchController, initialTeam: TeamSide = .home) {
        self.controller = controller
        self.initialTeam = initialTeam
        _team = State(initialValue: initialTeam)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    if let config = controller.config {
                        Text(config.team(team).name)
                            .font(.title3.weight(.semibold))
                    }
                    if let set = controller.state?.currentSet, let config = controller.config {
                        Text("Subs used: \(set.subsUsed(for: team)) / \(config.preset.substitutionsPerSet)")
                            .font(.subheadline)
                            .foregroundStyle(ShankioTheme.textSecondary)

                        HStack(alignment: .top, spacing: 20) {
                            substitutionSlot(
                                title: "Off",
                                arrow: "arrow.down",
                                selection: $playerOut,
                                players: onCourt(team: team, set: set, config: config),
                                tint: ShankioTheme.danger
                            )
                            substitutionSlot(
                                title: "On",
                                arrow: "arrow.up",
                                selection: $playerIn,
                                players: bench(team: team, set: set, config: config),
                                tint: ShankioTheme.success
                            )
                        }

                        substitutionCourt(
                            team: config.team(team),
                            lineup: set.lineup(for: team),
                            highlightedZone: playerOut.flatMap { set.lineup(for: team).zone(of: $0) }
                        )
                    }
                }
                .padding()
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .shankioScreen()
            .navigationTitle("Substitution")
            .navigationBarTitleDisplayMode(.inline)
            .onAppear { team = initialTeam }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Close") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Apply") {
                        if let playerOut, let playerIn {
                            controller.substitute(team: team, playerOut: playerOut, playerIn: playerIn)
                            dismiss()
                        }
                    }
                    .disabled(playerOut == nil || playerIn == nil)
                }
            }
        }
    }

    private func substitutionSlot(
        title: String,
        arrow: String,
        selection: Binding<UUID?>,
        players: [Player],
        tint: Color
    ) -> some View {
        let player = selection.wrappedValue.flatMap { controller.config?.player(id: $0) }
        return Menu {
            ForEach(players) { candidate in
                Button(candidate.shortLabel) {
                    selection.wrappedValue = candidate.id
                }
            }
            if selection.wrappedValue != nil {
                Button("Clear", role: .destructive) {
                    selection.wrappedValue = nil
                }
            }
        } label: {
            VStack(spacing: 10) {
                Image(systemName: arrow)
                    .font(.title.bold())
                    .foregroundStyle(tint)
                Text(title)
                    .font(.caption.weight(.bold))
                    .foregroundStyle(ShankioTheme.textSecondary)
                LineupJerseyView(
                    jerseyNumber: player?.jerseyNumber,
                    name: player?.displayName ?? "",
                    highlighted: player != nil,
                    width: 110,
                    height: 110
                )
                if player == nil {
                    Text("Tap")
                        .font(.caption2)
                        .foregroundStyle(ShankioTheme.textSecondary)
                } else {
                    Text(player?.shortLabel ?? "")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                }
            }
            .frame(maxWidth: .infinity, minHeight: 220)
            .padding(.vertical, 16)
            .background(Color.white.opacity(0.04), in: RoundedRectangle(cornerRadius: 16))
            .overlay(
                RoundedRectangle(cornerRadius: 16)
                    .stroke(player == nil ? Color.white.opacity(0.12) : tint.opacity(0.8), lineWidth: player == nil ? 1 : 2)
            )
        }
        .accessibilityLabel("\(title), \(player?.shortLabel ?? "empty")")
    }

    private func substitutionCourt(team: Team, lineup: RotationLineup, highlightedZone: Int?) -> some View {
        VStack(spacing: 8) {
            Text("NET")
                .font(.caption2.weight(.semibold))
                .foregroundStyle(ShankioTheme.textSecondary)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 4)
                .background(Color.white.opacity(0.06), in: Capsule())

            VStack(spacing: 8) {
                HStack(spacing: 8) {
                    zoneBox(4, team: team, lineup: lineup, highlighted: highlightedZone == 4)
                    zoneBox(3, team: team, lineup: lineup, highlighted: highlightedZone == 3)
                    zoneBox(2, team: team, lineup: lineup, highlighted: highlightedZone == 2)
                }
                HStack(spacing: 8) {
                    zoneBox(5, team: team, lineup: lineup, highlighted: highlightedZone == 5)
                    zoneBox(6, team: team, lineup: lineup, highlighted: highlightedZone == 6)
                    zoneBox(1, team: team, lineup: lineup, highlighted: highlightedZone == 1)
                }
            }
            .padding(10)
            .background(ShankioTheme.surfaceRaised, in: RoundedRectangle(cornerRadius: 16))
        }
    }

    private func zoneBox(_ zone: Int, team: Team, lineup: RotationLineup, highlighted: Bool) -> some View {
        let playerId = lineup.player(inZone: zone)
        let player = team.player(id: playerId)
        let canSelect = player?.isLibero != true
        return Button {
            toggleOffPlayer(playerId, canSelect: canSelect)
        } label: {
            VStack(spacing: 4) {
                Text(CourtZone.roman(zone))
                    .font(.caption.weight(.bold))
                    .foregroundStyle(highlighted ? ShankioTheme.amber : ShankioTheme.textSecondary)
                Text(player.map { "\($0.jerseyNumber)" } ?? "–")
                    .font(.headline.bold())
                    .foregroundStyle(.white)
            }
            .frame(maxWidth: .infinity, minHeight: 56)
            .background(highlighted ? ShankioTheme.amber.opacity(0.22) : Color.white.opacity(0.04), in: RoundedRectangle(cornerRadius: 12))
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(highlighted ? ShankioTheme.amber : Color.white.opacity(0.12), lineWidth: highlighted ? 2 : 1)
            )
        }
        .buttonStyle(.plain)
        .disabled(!canSelect)
        .accessibilityLabel("Zone \(CourtZone.roman(zone)), number \(player?.jerseyNumber ?? 0)\(highlighted ? ", coming off" : "")")
        .accessibilityHint(canSelect ? "Selects or clears the player coming off" : "Liberos cannot be substituted here")
    }

    private func toggleOffPlayer(_ playerId: UUID, canSelect: Bool) {
        guard canSelect else { return }
        if playerOut == playerId {
            playerOut = nil
        } else {
            playerOut = playerId
        }
    }

    private func onCourt(team: TeamSide, set: SetState, config: MatchConfig) -> [Player] {
        set.lineup(for: team).slots.compactMap { config.player(id: $0) }.filter { !$0.isLibero }
    }

    private func bench(team: TeamSide, set: SetState, config: MatchConfig) -> [Player] {
        let onCourt = Set(set.lineup(for: team).slots)
        return config.team(team).regularPlayers.filter { !onCourt.contains($0.id) }
    }
}

struct LiberoSheet: View {
    @Bindable var controller: MatchController
    @Environment(\.dismiss) private var dismiss
    @State private var team: TeamSide = .home
    @State private var playerOut: UUID?
    @State private var playerIn: UUID?

    var body: some View {
        NavigationStack {
            Form {
                Picker("Team", selection: $team) {
                    Text(controller.config?.home.name ?? "Home").tag(TeamSide.home)
                    Text(controller.config?.away.name ?? "Away").tag(TeamSide.away)
                }
                if let set = controller.state?.currentSet, let config = controller.config {
                    let libero = set.libero(for: team)
                    Text(libero.onCourtLibero == nil ? "No libero on court" : "Libero is on court")
                    Picker("Player out", selection: $playerOut) {
                        Text("Select").tag(Optional<UUID>.none)
                        ForEach(set.lineup(for: team).slots.compactMap { config.player(id: $0) }) { player in
                            Text("\(CourtZone.roman(set.lineup(for: team).zone(of: player.id) ?? 0)) \(player.shortLabel)").tag(Optional(player.id))
                        }
                    }
                    Picker("Player in", selection: $playerIn) {
                        Text("Select").tag(Optional<UUID>.none)
                        ForEach(candidates(team: team, set: set, config: config)) { player in
                            Text(player.shortLabel).tag(Optional(player.id))
                        }
                    }
                }
            }
            .navigationTitle("Libero")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Close") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Apply") {
                        if let playerOut, let playerIn {
                            controller.liberoReplace(team: team, playerOut: playerOut, playerIn: playerIn)
                            dismiss()
                        }
                    }
                }
            }
        }
    }

    private func candidates(team: TeamSide, set: SetState, config: MatchConfig) -> [Player] {
        let libero = set.libero(for: team)
        if let covered = libero.coveredPlayer, libero.onCourtLibero != nil {
            return [config.player(id: covered)].compactMap { $0 }
        }
        return config.team(team).liberos
    }
}

struct SanctionSheet: View {
    @Bindable var controller: MatchController
    @Environment(\.dismiss) private var dismiss
    @State private var team: TeamSide = .home
    @State private var card: CardType = .yellow
    @State private var playerId: UUID?
    @State private var bench = false

    var body: some View {
        NavigationStack {
            Form {
                Picker("Team", selection: $team) {
                    Text(controller.config?.home.name ?? "Home").tag(TeamSide.home)
                    Text(controller.config?.away.name ?? "Away").tag(TeamSide.away)
                }
                Picker("Card", selection: $card) {
                    ForEach(CardType.allCases, id: \.self) { card in
                        Text(card.rawValue.capitalized).tag(card)
                    }
                }
                Toggle("Bench / staff", isOn: $bench)
                if !bench, let config = controller.config {
                    Picker("Player", selection: $playerId) {
                        Text("Select").tag(Optional<UUID>.none)
                        ForEach(config.team(team).players) { player in
                            Text(player.shortLabel).tag(Optional(player.id))
                        }
                    }
                }
            }
            .navigationTitle("Sanction")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Close") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Log") {
                        let target: SanctionTarget = bench ? .bench : .player(playerId ?? UUID())
                        if bench || playerId != nil {
                            controller.sanction(team: team, card: card, target: target)
                            dismiss()
                        }
                    }
                }
            }
        }
    }
}

struct MatchLogView: View {
    @Bindable var controller: MatchController
    @Environment(\.dismiss) private var dismiss
    @State private var filter = "All"

    var body: some View {
        let rows = controller.session.map { ScoresheetExporter.rows(config: $0.config, events: $0.events) } ?? []
        let filtered = Array(rows.filter { filter == "All" || $0.eventType == filter }.reversed())
        List(filtered.indices, id: \.self) { index in
            let row = filtered[index]
            VStack(alignment: .leading, spacing: 4) {
                Text("Set \(row.setIndex) · \(row.eventType)")
                    .font(.headline)
                Text("\(row.homeScore)–\(row.awayScore)  \(row.detail)")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
        .navigationTitle("Match log")
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Close") { dismiss() }
            }
            ToolbarItem(placement: .primaryAction) {
                Menu(filter) {
                    Button("All") { filter = "All" }
                    Button("Points") { filter = "rallyWon" }
                    Button("Subs") { filter = "substitution" }
                    Button("Timeouts") { filter = "timeout" }
                    Button("Cards") { filter = "sanction" }
                }
            }
        }
    }
}
