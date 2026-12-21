import SwiftUI
import ShankioCore

private enum LineupTeamTab: String, CaseIterable, Identifiable {
    case home
    case away

    var id: String { rawValue }
}

struct LineupEntryView: View {
    let config: MatchConfig
    let suggestedFirstServer: TeamSide
    var onStart: (RotationLineup, RotationLineup, TeamSide) -> Void

    @State private var homeSlots: [UUID?] = Array(repeating: nil, count: 6)
    @State private var awaySlots: [UUID?] = Array(repeating: nil, count: 6)
    @State private var selectedTab: LineupTeamTab = .home
    @State private var firstServer: TeamSide = .home
    @State private var error: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Starting lineup")
                        .font(.largeTitle.bold())
                    Text("Tap a zone on the court to assign a player. Each player can only occupy one zone. Zone 1 is the service position.")
                        .foregroundStyle(ShankioTheme.textSecondary)
                }

                Picker("Team", selection: $selectedTab) {
                    Text(config.home.name).tag(LineupTeamTab.home)
                    Text(config.away.name).tag(LineupTeamTab.away)
                }
                .pickerStyle(.segmented)

                Group {
                    switch selectedTab {
                    case .home:
                        EditableCourtLineupView(
                            team: config.home,
                            slots: $homeSlots,
                            servesFirst: firstServer == .home
                        )
                        servesFirstControl(for: .home, name: config.home.name)
                    case .away:
                        EditableCourtLineupView(
                            team: config.away,
                            slots: $awaySlots,
                            servesFirst: firstServer == .away
                        )
                        servesFirstControl(for: .away, name: config.away.name)
                    }
                }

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
            selectedTab = suggestedFirstServer == .away ? .away : .home
        }
    }

    private func servesFirstControl(for side: TeamSide, name: String) -> some View {
        Button {
            firstServer = side
        } label: {
            HStack {
                Image(systemName: firstServer == side ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(firstServer == side ? ShankioTheme.amber : ShankioTheme.textSecondary)
                Text("\(name) serves first this set")
                    .foregroundStyle(.white)
                Spacer()
            }
            .padding()
            .background(ShankioTheme.surface, in: RoundedRectangle(cornerRadius: 12))
        }
        .buttonStyle(.plain)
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
        error = nil
        onStart(home, away, firstServer)
    }

    private func lineup(from slots: [UUID?]) -> RotationLineup? {
        let ids = slots.compactMap { $0 }
        guard ids.count == 6, Set(ids).count == 6 else { return nil }
        return RotationLineup(slots: ids)
    }
}