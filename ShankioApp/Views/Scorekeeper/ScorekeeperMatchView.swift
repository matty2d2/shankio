import SwiftUI
import UIKit
import ShankioCore

struct ScorekeeperMatchView: View {
    @Bindable var controller: MatchController
    @State private var sheet: ScorekeeperSheet?
    @State private var showExport = false

    var body: some View {
        Group {
            if let session = controller.session {
                switch session.state.phase {
                case .awaitingLineup:
                    LineupEntryView(
                        config: session.config,
                        suggestedFirstServer: session.state.suggestedFirstServer
                    ) { home, away, server in
                        controller.startSet(lineupHome: home, lineupAway: away, firstServer: server)
                    }
                case .setBreak:
                    if let prompt = session.state.pendingSideChange {
                        VStack(spacing: 20) {
                            Text("Set complete")
                                .font(.title2.bold())
                            SideChangeBanner(prompt: prompt) {
                                controller.acknowledgeSideChange()
                            }
                        }
                        .padding()
                    } else {
                        LineupEntryView(
                            config: session.config,
                            suggestedFirstServer: session.state.suggestedFirstServer
                        ) { home, away, server in
                            controller.startSet(lineupHome: home, lineupAway: away, firstServer: server)
                        }
                    }
                case .inPlay, .complete:
                    live(session)
                }
            } else {
                Text("No active match")
            }
        }
        .shankioScreen()
        .navigationTitle("Scorekeeper")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                Button("Export") { showExport = true }
            }
        }
        .onAppear { UIApplication.shared.isIdleTimerDisabled = true }
        .onDisappear { UIApplication.shared.isIdleTimerDisabled = false }
        .sheet(item: $sheet) { item in
            switch item {
            case .sub: SubstitutionSheet(controller: controller)
            case .libero: LiberoSheet(controller: controller)
            case .sanction: SanctionSheet(controller: controller)
            case .score: ScoreEditSheet(controller: controller)
            case .log:
                NavigationStack { MatchLogView(controller: controller) }
            }
        }
        .sheet(isPresented: $showExport) {
            ExportSheet(controller: controller)
        }
        .alert("Confirm rally", isPresented: Binding(
            get: { controller.pendingServerConfirmation != nil },
            set: { if !$0 { controller.pendingServerConfirmation = nil } }
        )) {
            Button("Log point anyway") { controller.confirmPendingRally() }
            Button("Cancel", role: .cancel) { controller.pendingServerConfirmation = nil }
        } message: {
            Text(controller.banner ?? "Wrong server")
        }
    }

    private func live(_ session: MatchSession) -> some View {
        let state = session.state
        return ScrollView {
            VStack(spacing: 16) {
                header(session)
                if let prompt = state.pendingSideChange {
                    SideChangeBanner(prompt: prompt) {
                        controller.acknowledgeSideChange()
                    }
                }
                if let banner = controller.banner, state.pendingSideChange == nil {
                    Text(banner).foregroundStyle(ShankioTheme.amber)
                }
                if let set = state.currentSet {
                    courts(session, set: set)
                    if state.phase == .inPlay {
                        pointRow(session)
                    }
                    toolRow
                    Text("Subs \(set.subsUsedHome)/\(session.config.preset.substitutionsPerSet) · TO \(set.timeoutsUsedHome)/\(session.config.preset.timeoutsPerSetPerTeam)    |    Subs \(set.subsUsedAway)/\(session.config.preset.substitutionsPerSet) · TO \(set.timeoutsUsedAway)/\(session.config.preset.timeoutsPerSetPerTeam)")
                        .font(.footnote)
                        .foregroundStyle(ShankioTheme.textSecondary)
                }
            }
            .padding()
        }
    }

    private func header(_ session: MatchSession) -> some View {
        let set = session.state.currentSet
        return HStack {
            VStack(alignment: .leading) {
                Text(session.config.home.name).font(.headline)
                Text("\(set?.scoreHome ?? 0)")
                    .font(.system(size: 56, weight: .bold, design: .rounded))
                Text("Sets \(session.state.setsWonHome)")
            }
            Spacer()
            VStack {
                Text("Set \(set?.index ?? 1)")
                    .font(.title3.weight(.semibold))
                if let set {
                    let server = session.config.player(id: set.lineup(for: set.servingTeam).server)
                    Text("Serve #\(server?.jerseyNumber ?? 0)")
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(ShankioTheme.amber, in: Capsule())
                        .foregroundStyle(.black)
                }
            }
            Spacer()
            VStack(alignment: .trailing) {
                Text(session.config.away.name).font(.headline)
                Text("\(set?.scoreAway ?? 0)")
                    .font(.system(size: 56, weight: .bold, design: .rounded))
                Text("Sets \(session.state.setsWonAway)")
            }
        }
        .padding()
        .background(ShankioTheme.surface, in: RoundedRectangle(cornerRadius: 18))
        .accessibilityElement(children: .combine)
    }

    private func courts(_ session: MatchSession, set: SetState) -> some View {
        let leftTeam: TeamSide = set.homeCourtSide == .left ? .home : .away
        let rightTeam: TeamSide = leftTeam.opponent
        return HStack(alignment: .top, spacing: 16) {
            CourtDiagramView(
                team: session.config.team(leftTeam),
                lineup: set.lineup(for: leftTeam),
                serving: set.servingTeam == leftTeam,
                liberoId: set.libero(for: leftTeam).onCourtLibero
            )
            CourtDiagramView(
                team: session.config.team(rightTeam),
                lineup: set.lineup(for: rightTeam),
                serving: set.servingTeam == rightTeam,
                liberoId: set.libero(for: rightTeam).onCourtLibero
            )
        }
    }

    private func pointRow(_ session: MatchSession) -> some View {
        HStack(spacing: 12) {
            Button("Point \(session.config.home.name)") { controller.awardPoint(to: .home) }
                .font(.title2.bold())
                .frame(maxWidth: .infinity, minHeight: 72)
                .buttonStyle(.borderedProminent)
                .tint(ShankioTheme.color(hex: session.config.home.colorHex))
            Button("Point \(session.config.away.name)") { controller.awardPoint(to: .away) }
                .font(.title2.bold())
                .frame(maxWidth: .infinity, minHeight: 72)
                .buttonStyle(.borderedProminent)
                .tint(ShankioTheme.color(hex: session.config.away.colorHex))
        }
    }

    private var toolRow: some View {
        let columns = [GridItem(.adaptive(minimum: 110), spacing: 10)]
        return LazyVGrid(columns: columns, spacing: 10) {
            tool("Undo", "arrow.uturn.backward") { controller.undo() }
            tool("Sub", "arrow.left.arrow.right") { sheet = .sub }
            tool("Libero", "l.circle") { sheet = .libero }
            tool("Timeout H", "pause.circle") { controller.timeout(.home) }
            tool("Timeout A", "pause.circle") { controller.timeout(.away) }
            tool("Card", "rectangle.portrait.fill") { sheet = .sanction }
            tool("Edit score", "pencil") { sheet = .score }
            tool("Log", "list.bullet.rectangle") { sheet = .log }
        }
    }

    private func tool(_ title: String, _ icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 6) {
                Image(systemName: icon)
                Text(title).font(.caption.weight(.semibold))
            }
            .frame(maxWidth: .infinity, minHeight: 64)
        }
        .buttonStyle(.bordered)
    }
}

private enum ScorekeeperSheet: String, Identifiable {
    case sub, libero, sanction, score, log
    var id: String { rawValue }
}
