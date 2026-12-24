import SwiftUI
import ShankioCore

struct LineupEntryView: View {
    let config: MatchConfig
    let setIndex: Int
    let suggestedFirstServer: TeamSide
    var onStart: (RotationLineup, RotationLineup, TeamSide) -> Void

    @State private var homeSlots: [UUID?] = Array(repeating: nil, count: 6)
    @State private var awaySlots: [UUID?] = Array(repeating: nil, count: 6)
    @State private var firstServer: TeamSide = .home
    @State private var error: String?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Starting lineup")
                        .font(.largeTitle.bold())
                    Text("Tap a zone on the court to assign a player. Each player can only occupy one zone. Zone I is the service position.")
                        .foregroundStyle(ShankioTheme.textSecondary)
                }

                HStack(alignment: .top, spacing: 16) {
                    lineupColumn(team: config.home, slots: $homeSlots, side: .home)
                    lineupColumn(team: config.away, slots: $awaySlots, side: .away)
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
        }
    }

    private func lineupColumn(team: Team, slots: Binding<[UUID?]>, side: TeamSide) -> some View {
        VStack(spacing: 12) {
            EditableCourtLineupView(
                team: team,
                slots: slots,
                servesFirst: firstServer == side
            )
            if choosesFirstServer {
                servesFirstControl(for: side, name: team.name)
            } else if firstServer == side {
                Text("\(team.name) serves first this set")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(ShankioTheme.amber)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding()
                    .background(ShankioTheme.surface, in: RoundedRectangle(cornerRadius: 12))
            }
        }
        .frame(maxWidth: .infinity, alignment: .top)
    }

    private var choosesFirstServer: Bool {
        setIndex == 1 || setIndex == 5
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