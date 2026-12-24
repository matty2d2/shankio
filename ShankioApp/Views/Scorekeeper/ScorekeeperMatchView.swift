import SwiftUI
import UIKit
import ShankioCore

struct ScorekeeperMatchView: View {
    @Bindable var controller: MatchController
    @State private var sheet: ScorekeeperSheet?
    @State private var showExport = false
    @State private var confirmedFinalScoresheet = false
    @State private var swappedDisplaySides = false

    var body: some View {
        Group {
            if let session = controller.session {
                switch session.state.phase {
                case .awaitingLineup:
                    LineupEntryView(
                        config: session.config,
                        setIndex: session.state.nextSetIndex,
                        suggestedFirstServer: session.state.suggestedFirstServer,
                        suggestedHomeCourtSide: session.state.suggestedHomeCourtSide
                    ) { home, away, server, homeCourtSide in
                        controller.startSet(
                            lineupHome: home,
                            lineupAway: away,
                            firstServer: server,
                            homeCourtSide: homeCourtSide
                        )
                    }
                case .setBreak:
                    if session.state.pendingSideChange?.reason == .betweenSets {
                        SetScoresheetConfirmationView(controller: controller) {
                            controller.acknowledgeSideChange()
                        }
                    } else {
                        LineupEntryView(
                            config: session.config,
                            setIndex: session.state.nextSetIndex,
                            suggestedFirstServer: session.state.suggestedFirstServer,
                            suggestedHomeCourtSide: session.state.suggestedHomeCourtSide
                        ) { home, away, server, homeCourtSide in
                            controller.startSet(
                                lineupHome: home,
                                lineupAway: away,
                                firstServer: server,
                                homeCourtSide: homeCourtSide
                            )
                        }
                    }
                case .complete:
                    if session.config.officialsSignedOff {
                        live(session)
                    } else if !confirmedFinalScoresheet {
                        SetScoresheetConfirmationView(controller: controller) {
                            confirmedFinalScoresheet = true
                        }
                    } else {
                        OfficialSignOffView(controller: controller)
                    }
                case .inPlay:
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
        .onChange(of: controller.state?.phase) { _, phase in
            if phase != .complete {
                confirmedFinalScoresheet = false
            }
        }
        .sheet(item: $sheet) { item in
            switch item {
            case .sub(let team, let playerOut):
                SubstitutionSheet(controller: controller, initialTeam: team, initialPlayerOut: playerOut)
            case .sanction: SanctionSheet(controller: controller)
            case .remarks: RemarksSheet(controller: controller)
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
        .matchToast(controller.toast)
        .undoTimingConfirmation(controller)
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
                    toolRow
                }
            }
            .padding()
        }
    }

    private func header(_ session: MatchSession) -> some View {
        let set = session.state.currentSet
        let inPlay = session.state.phase == .inPlay
        let left = displaySide(.left)
        let right = displaySide(.right)
        return HStack(alignment: .top, spacing: 12) {
            teamScoreColumn(
                session: session,
                set: set,
                side: left,
                showActions: inPlay,
                alignment: .leading
            )
            VStack(spacing: 8) {
                Button {
                    swappedDisplaySides.toggle()
                } label: {
                    Image(systemName: "arrow.left.arrow.right")
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(.gray)
                        .frame(width: 44, height: 44)
                }
                .buttonStyle(.bordered)
                .tint(.gray)
                .accessibilityLabel("Swap team sides")
                Text("Set \(set?.index ?? 1)")
                    .font(.title3.weight(.semibold))
            }
            .padding(.top, 8)
            teamScoreColumn(
                session: session,
                set: set,
                side: right,
                showActions: inPlay,
                alignment: .trailing
            )
        }
        .padding()
        .background(ShankioTheme.surface, in: RoundedRectangle(cornerRadius: 18))
    }

    private func teamScoreColumn(
        session: MatchSession,
        set: SetState?,
        side: TeamSide,
        showActions: Bool,
        alignment: HorizontalAlignment
    ) -> some View {
        let team = session.config.team(side)
        let score = side == .home ? (set?.scoreHome ?? 0) : (set?.scoreAway ?? 0)
        let sets = side == .home ? session.state.setsWonHome : session.state.setsWonAway
        let timeoutsUsed = side == .home ? (set?.timeoutsUsedHome ?? 0) : (set?.timeoutsUsedAway ?? 0)
        let subsUsed = side == .home ? (set?.subsUsedHome ?? 0) : (set?.subsUsedAway ?? 0)
        return scoreColumn(
            name: team.name,
            designation: session.designation(for: side),
            score: score,
            sets: sets,
            color: team.colorHex,
            side: side,
            showActions: showActions,
            timeoutsUsed: timeoutsUsed,
            timeoutsAllowed: session.config.preset.timeoutsPerSetPerTeam,
            subsUsed: subsUsed,
            subsAllowed: session.config.preset.substitutionsPerSet,
            alignment: alignment
        )
    }

    private func scoreColumn(
        name: String,
        designation: String,
        score: Int,
        sets: Int,
        color: String,
        side: TeamSide,
        showActions: Bool,
        timeoutsUsed: Int,
        timeoutsAllowed: Int,
        subsUsed: Int,
        subsAllowed: Int,
        alignment: HorizontalAlignment
    ) -> some View {
        VStack(alignment: alignment, spacing: 8) {
            if showActions {
                pointButton(
                    name: name,
                    designation: designation,
                    score: score,
                    sets: sets,
                    color: color,
                    side: side,
                    alignment: alignment
                )
            } else {
                scoreSummary(name: name, designation: designation, score: score, sets: sets, alignment: alignment, onButton: false)
            }
            if showActions {
                HStack(spacing: 8) {
                    Button {
                        controller.timeout(side)
                    } label: {
                        Label("Timeout \(timeoutsUsed)/\(timeoutsAllowed)", systemImage: "pause.circle")
                            .font(.subheadline.weight(.semibold))
                            .frame(maxWidth: .infinity, minHeight: 44)
                    }
                    .buttonStyle(.bordered)
                    .disabled(timeoutsUsed >= timeoutsAllowed)

                    Button {
                        sheet = .sub(side, nil)
                    } label: {
                        Label("Sub \(subsUsed)/\(subsAllowed)", systemImage: "arrow.up.arrow.down")
                            .font(.subheadline.weight(.semibold))
                            .frame(maxWidth: .infinity, minHeight: 44)
                    }
                    .buttonStyle(.bordered)
                    .disabled(subsAllowed == 0 || subsUsed >= subsAllowed)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: alignment == .leading ? .leading : .trailing)
    }

    private func pointButton(
        name: String,
        designation: String,
        score: Int,
        sets: Int,
        color: String,
        side: TeamSide,
        alignment: HorizontalAlignment
    ) -> some View {
        Button {
            controller.awardPoint(to: side)
        } label: {
            scoreSummary(name: name, designation: designation, score: score, sets: sets, alignment: alignment, onButton: true)
                .frame(maxWidth: .infinity, minHeight: 96, alignment: alignment == .leading ? .leading : .trailing)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
        }
        .buttonStyle(PointAwardButtonStyle(color: ShankioTheme.color(hex: color)))
        .accessibilityLabel("Award point to team \(designation) \(name), score \(score), sets \(sets)")
    }

    private func scoreSummary(
        name: String,
        designation: String,
        score: Int,
        sets: Int,
        alignment: HorizontalAlignment,
        onButton: Bool
    ) -> some View {
        VStack(alignment: alignment, spacing: 4) {
            HStack(spacing: 8) {
                if alignment == .trailing {
                    Text(name)
                        .font(.headline)
                        .lineLimit(1)
                    designationBadge(designation, onButton: onButton)
                } else {
                    designationBadge(designation, onButton: onButton)
                    Text(name)
                        .font(.headline)
                        .lineLimit(1)
                }
            }
            Text("\(score)")
                .font(.system(size: 56, weight: .bold, design: .rounded))
            Text("Sets \(sets)")
                .font(.subheadline)
                .foregroundStyle(onButton ? Color.white.opacity(0.86) : ShankioTheme.textSecondary)
        }
        .foregroundStyle(onButton ? Color.white : Color.primary)
        .frame(maxWidth: .infinity, alignment: alignment == .leading ? .leading : .trailing)
    }

    private func designationBadge(_ designation: String, onButton: Bool) -> some View {
        Text(designation)
            .font(.headline.weight(.bold))
            .frame(width: 28, height: 28)
            .background(
                Circle().fill(onButton ? Color.white.opacity(0.22) : ShankioTheme.surfaceRaised)
            )
    }

    private func courts(_ session: MatchSession, set: SetState) -> some View {
        let leftTeam = displaySide(.left)
        let rightTeam = displaySide(.right)
        return HStack(alignment: .top, spacing: 16) {
            CourtDiagramView(
                team: session.config.team(leftTeam),
                lineup: set.lineup(for: leftTeam),
                serving: set.servingTeam == leftTeam,
                liberoId: set.libero(for: leftTeam).onCourtLibero,
                showsJersey: true,
                captainId: session.state.captain(for: leftTeam),
                onPlayerTap: substitutionTap(session: session, set: set, team: leftTeam)
            )
            CourtDiagramView(
                team: session.config.team(rightTeam),
                lineup: set.lineup(for: rightTeam),
                serving: set.servingTeam == rightTeam,
                liberoId: set.libero(for: rightTeam).onCourtLibero,
                showsJersey: true,
                captainId: session.state.captain(for: rightTeam),
                onPlayerTap: substitutionTap(session: session, set: set, team: rightTeam)
            )
        }
    }

    private func substitutionTap(session: MatchSession, set: SetState, team: TeamSide) -> ((UUID) -> Void)? {
        let allowed = session.config.preset.substitutionsPerSet
        guard session.state.phase == .inPlay, allowed > 0, set.subsUsed(for: team) < allowed else {
            return nil
        }
        return { playerId in
            sheet = .sub(team, playerId)
        }
    }

    private func displaySide(_ courtSide: CourtSide) -> TeamSide {
        let homeOnLeft = !swappedDisplaySides
        if courtSide == .left {
            return homeOnLeft ? .home : .away
        }
        return homeOnLeft ? .away : .home
    }

    private var toolRow: some View {
        let columns = [GridItem(.adaptive(minimum: 110), spacing: 10)]
        return LazyVGrid(columns: columns, spacing: 10) {
            tool("Undo", "arrow.uturn.backward") { controller.requestUndo() }
            tool("Card", "rectangle.portrait.fill") { sheet = .sanction }
            tool("Remarks", "text.alignleft") { sheet = .remarks }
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

private enum ScorekeeperSheet: Identifiable {
    case sub(TeamSide, UUID?)
    case sanction
    case remarks
    case log

    var id: String {
        switch self {
        case .sub(let team, let playerOut):
            return "sub-\(team.rawValue)-\(playerOut?.uuidString ?? "none")"
        case .sanction: return "sanction"
        case .remarks: return "remarks"
        case .log: return "log"
        }
    }
}
