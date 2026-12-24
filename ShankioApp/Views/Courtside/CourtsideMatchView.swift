import SwiftUI
import UIKit
import ShankioCore

struct CourtsideMatchView: View {
    @Bindable var controller: MatchController
    var isPad: Bool
    @State private var showExport = false
    @State private var confirmServerTeam: TeamSide?

    var body: some View {
        Group {
            if let session = controller.session {
                content(session)
            } else {
                Text("No active match")
            }
        }
        .shankioScreen()
        .navigationTitle("Courtside")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button("Export") { showExport = true }
            }
        }
        .sheet(isPresented: $showExport) {
            ExportSheet(controller: controller)
        }
        .onAppear {
            UIApplication.shared.isIdleTimerDisabled = true
            controller.startCourtsideSetIfNeeded()
        }
        .onDisappear {
            UIApplication.shared.isIdleTimerDisabled = false
        }
        .onChange(of: controller.state?.phase) { _, phase in
            if phase == .setBreak {
                // wait for side-change acknowledgement, then start next set
            }
        }
        .alert("Confirm rally", isPresented: Binding(
            get: { controller.pendingServerConfirmation != nil },
            set: { if !$0 { controller.pendingServerConfirmation = nil } }
        )) {
            Button("Log point anyway") { controller.confirmPendingRally() }
            Button("Cancel", role: .cancel) { controller.pendingServerConfirmation = nil }
        } message: {
            Text(controller.banner ?? "The serving player does not match the rotation.")
        }
        .matchToast(controller.toast)
        .undoTimingConfirmation(controller)
    }

    @ViewBuilder
    private func content(_ session: MatchSession) -> some View {
        let state = session.state
        ScrollView {
            VStack(spacing: 16) {
                scoreHeader(session)
                if let prompt = state.pendingSideChange {
                    SideChangeBanner(prompt: prompt) {
                        if controller.state?.phase == .setBreak {
                            controller.continueCourtsideAfterSideChange()
                        } else {
                            controller.acknowledgeSideChange()
                        }
                    }
                }
                if let banner = controller.banner, state.pendingSideChange == nil {
                    Text(banner)
                        .font(.subheadline)
                        .foregroundStyle(ShankioTheme.amber)
                        .frame(maxWidth: .infinity)
                }

                if isPad, let set = state.currentSet {
                    HStack(alignment: .top, spacing: 16) {
                        court(session, side: set.courtSide(for: .home) == .left ? .home : .away, set: set)
                        court(session, side: set.courtSide(for: .home) == .left ? .away : .home, set: set)
                    }
                } else if let set = state.currentSet {
                    serverBadge(session, set: set)
                    HStack(alignment: .top, spacing: 12) {
                        CourtDiagramView(
                            team: session.config.home,
                            lineup: set.lineupHome,
                            serving: set.servingTeam == .home,
                            liberoId: set.liberoHome.onCourtLibero,
                            compact: true
                        )
                        CourtDiagramView(
                            team: session.config.away,
                            lineup: set.lineupAway,
                            serving: set.servingTeam == .away,
                            liberoId: set.liberoAway.onCourtLibero,
                            compact: true
                        )
                    }
                }

                if state.phase == .inPlay {
                    pointButtons(session)
                } else if state.phase == .complete {
                    Text("Match complete")
                        .font(.title.bold())
                }

                HStack(spacing: 12) {
                    Button("Undo") { controller.requestUndo() }
                        .buttonStyle(.bordered)
                        .frame(maxWidth: .infinity, minHeight: 52)
                    Button("Confirm server") { confirmServerTeam = state.currentSet?.servingTeam }
                        .buttonStyle(.bordered)
                        .frame(maxWidth: .infinity, minHeight: 52)
                        .disabled(state.phase != .inPlay)
                }
            }
            .padding()
        }
        .sheet(isPresented: Binding(
            get: { confirmServerTeam != nil },
            set: { if !$0 { confirmServerTeam = nil } }
        )) {
            if let team = confirmServerTeam, let set = state.currentSet {
                serverPicker(session: session, team: team, set: set)
            }
        }
    }

    private func court(_ session: MatchSession, side: TeamSide, set: SetState) -> some View {
        CourtDiagramView(
            team: session.config.team(side),
            lineup: set.lineup(for: side),
            serving: set.servingTeam == side,
            liberoId: set.libero(for: side).onCourtLibero
        )
    }

    private func scoreHeader(_ session: MatchSession) -> some View {
        let state = session.state
        let set = state.currentSet
        return VStack(spacing: 8) {
            Text("Set \(set?.index ?? state.nextSetIndex) · \(session.config.preset.name)")
                .font(.subheadline)
                .foregroundStyle(ShankioTheme.textSecondary)
            HStack {
                scoreBlock(name: session.config.home.name, score: set?.scoreHome ?? 0, sets: state.setsWonHome, color: session.config.home.colorHex)
                Text("–").font(.largeTitle.bold())
                scoreBlock(name: session.config.away.name, score: set?.scoreAway ?? 0, sets: state.setsWonAway, color: session.config.away.colorHex)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Score \(session.config.home.name) \(set?.scoreHome ?? 0), \(session.config.away.name) \(set?.scoreAway ?? 0)")
    }

    private func scoreBlock(name: String, score: Int, sets: Int, color: String) -> some View {
        VStack {
            Text(name).font(.headline).lineLimit(1)
            Text("\(score)")
                .font(.system(size: 64, weight: .bold, design: .rounded))
            Text("Sets \(sets)")
                .font(.caption)
                .foregroundStyle(ShankioTheme.textSecondary)
        }
        .frame(maxWidth: .infinity)
        .padding()
        .background(ShankioTheme.color(hex: color).opacity(0.18), in: RoundedRectangle(cornerRadius: 18))
    }

    private func serverBadge(_ session: MatchSession, set: SetState) -> some View {
        let serverId = set.lineup(for: set.servingTeam).server
        let player = session.config.player(id: serverId)
        return HStack {
            Image(systemName: "sportscourt.fill")
            Text("Server \(session.config.team(set.servingTeam).name) · #\(player?.jerseyNumber ?? 0)")
                .font(.title3.weight(.semibold))
        }
        .frame(maxWidth: .infinity, minHeight: 48)
        .background(ShankioTheme.amber.opacity(0.2), in: RoundedRectangle(cornerRadius: 12))
        .accessibilityLabel("Serving team \(session.config.team(set.servingTeam).name), shirt \(player?.jerseyNumber ?? 0)")
    }

    private func pointButtons(_ session: MatchSession) -> some View {
        VStack(spacing: 12) {
            Button {
                controller.awardPoint(to: .home)
            } label: {
                Text("Point \(session.config.home.name)")
                    .font(.title.bold())
                    .frame(maxWidth: .infinity, minHeight: 84)
            }
            .buttonStyle(PointAwardButtonStyle(color: ShankioTheme.color(hex: session.config.home.colorHex)))

            Button {
                controller.awardPoint(to: .away)
            } label: {
                Text("Point \(session.config.away.name)")
                    .font(.title.bold())
                    .frame(maxWidth: .infinity, minHeight: 84)
            }
            .buttonStyle(PointAwardButtonStyle(color: ShankioTheme.color(hex: session.config.away.colorHex)))
        }
    }

    private func serverPicker(session: MatchSession, team: TeamSide, set: SetState) -> some View {
        NavigationStack {
            List(session.config.team(team).players) { player in
                Button {
                    controller.confirmedServer = player.id
                    confirmServerTeam = nil
                } label: {
                    HStack {
                        Text(player.shortLabel)
                        if player.id == set.lineup(for: team).server {
                            Spacer()
                            Text("Expected").foregroundStyle(ShankioTheme.amber)
                        }
                    }
                }
            }
            .navigationTitle("Who served?")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { confirmServerTeam = nil }
                }
            }
        }
        .presentationDetents([.medium])
    }
}
