import SwiftUI
import ShankioCore

struct LineupEntryView: View {
    let config: MatchConfig
    let suggestedFirstServer: TeamSide
    var onStart: (RotationLineup, RotationLineup, TeamSide) -> Void

    @State private var homeSlots: [UUID?] = Array(repeating: nil, count: 6)
    @State private var awaySlots: [UUID?] = Array(repeating: nil, count: 6)
    @State private var firstServer: TeamSide = .home
    @State private var error: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("Starting lineup")
                    .font(.largeTitle.bold())
                Text("Assign zones 1–6. Zone 1 is the first server for the serving team. Liberos stay off the starting six.")
                    .foregroundStyle(ShankioTheme.textSecondary)

                Picker("First server", selection: $firstServer) {
                    Text(config.home.name).tag(TeamSide.home)
                    Text(config.away.name).tag(TeamSide.away)
                }
                .pickerStyle(.segmented)

                lineupEditor(title: config.home.name, team: config.home, slots: $homeSlots)
                lineupEditor(title: config.away.name, team: config.away, slots: $awaySlots)

                if let error {
                    Text(error).foregroundStyle(ShankioTheme.danger)
                }

                Button("Start set") { submit() }
                    .buttonStyle(.borderedProminent)
                    .tint(ShankioTheme.amber)
                    .frame(maxWidth: .infinity, minHeight: 56)
            }
            .padding()
        }
        .shankioScreen()
        .onAppear {
            firstServer = suggestedFirstServer
            homeSlots = defaultSlots(config.home)
            awaySlots = defaultSlots(config.away)
        }
    }

    private func lineupEditor(title: String, team: Team, slots: Binding<[UUID?]>) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(.title3.weight(.semibold))
            ForEach(0..<6, id: \.self) { index in
                Picker("Zone \(index + 1)", selection: slots[index]) {
                    Text("Select").tag(Optional<UUID>.none)
                    ForEach(team.regularPlayers) { player in
                        Text(player.shortLabel).tag(Optional(player.id))
                    }
                }
            }
        }
        .padding()
        .background(ShankioTheme.surface, in: RoundedRectangle(cornerRadius: 16))
    }

    private func defaultSlots(_ team: Team) -> [UUID?] {
        let ids = team.regularPlayers.prefix(6).map(\.id)
        return (0..<6).map { $0 < ids.count ? ids[$0] : nil }
    }

    private func submit() {
        guard let home = lineup(from: homeSlots), let away = lineup(from: awaySlots) else {
            error = "Fill all six zones for both teams with unique players."
            return
        }
        onStart(home, away, firstServer)
    }

    private func lineup(from slots: [UUID?]) -> RotationLineup? {
        let ids = slots.compactMap { $0 }
        guard ids.count == 6, Set(ids).count == 6 else { return nil }
        return RotationLineup(slots: ids)
    }
}
