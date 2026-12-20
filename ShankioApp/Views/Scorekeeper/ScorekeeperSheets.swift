import SwiftUI
import ShankioCore

struct SubstitutionSheet: View {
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
                    Picker("Player out", selection: $playerOut) {
                        Text("Select").tag(Optional<UUID>.none)
                        ForEach(onCourt(team: team, set: set, config: config)) { player in
                            Text(player.shortLabel).tag(Optional(player.id))
                        }
                    }
                    Picker("Player in", selection: $playerIn) {
                        Text("Select").tag(Optional<UUID>.none)
                        ForEach(bench(team: team, set: set, config: config)) { player in
                            Text(player.shortLabel).tag(Optional(player.id))
                        }
                    }
                    Text("Subs used: \(set.subsUsed(for: team)) / \(config.preset.substitutionsPerSet)")
                }
            }
            .navigationTitle("Substitution")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Close") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Apply") {
                        if let playerOut, let playerIn {
                            controller.substitute(team: team, playerOut: playerOut, playerIn: playerIn)
                            dismiss()
                        }
                    }
                }
            }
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
                            Text("Z\(set.lineup(for: team).zone(of: player.id) ?? 0) \(player.shortLabel)").tag(Optional(player.id))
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

struct ScoreEditSheet: View {
    @Bindable var controller: MatchController
    @Environment(\.dismiss) private var dismiss
    @State private var home = 0
    @State private var away = 0
    @State private var reason = "Referee decision"

    var body: some View {
        NavigationStack {
            Form {
                Stepper("Home \(home)", value: $home, in: 0...99)
                Stepper("Away \(away)", value: $away, in: 0...99)
                TextField("Reason", text: $reason)
                Text("Rotation stays as logged. The override is flagged on the scoresheet.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            .navigationTitle("Edit score")
            .onAppear {
                home = controller.state?.currentSet?.scoreHome ?? 0
                away = controller.state?.currentSet?.scoreAway ?? 0
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Close") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        controller.overrideScore(home: home, away: away, reason: reason)
                        dismiss()
                    }
                }
            }
        }
    }
}

struct MatchLogView: View {
    @Bindable var controller: MatchController
    @State private var filter = "All"

    var body: some View {
        let rows = controller.session.map { ScoresheetExporter.rows(config: $0.config, events: $0.events) } ?? []
        let filtered = rows.filter { filter == "All" || $0.eventType == filter }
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
