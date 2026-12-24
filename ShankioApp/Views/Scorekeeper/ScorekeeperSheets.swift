import SwiftUI
import UIKit
import ShankioCore

struct SubstitutionSheet: View {
    @Bindable var controller: MatchController
    var initialTeam: TeamSide = .home
    var initialPlayerOut: UUID? = nil
    @Environment(\.dismiss) private var dismiss
    @State private var team: TeamSide
    @State private var playerOut: UUID?
    @State private var playerIn: UUID?
    @State private var captainChoice: UUID?

    init(controller: MatchController, initialTeam: TeamSide = .home, initialPlayerOut: UUID? = nil) {
        self.controller = controller
        self.initialTeam = initialTeam
        self.initialPlayerOut = initialPlayerOut
        _team = State(initialValue: initialTeam)
        _playerOut = State(initialValue: initialPlayerOut)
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
                            highlightedZone: playerOut.flatMap { set.lineup(for: team).zone(of: $0) },
                            captainId: controller.state?.captain(for: team)
                        )

                        if captainMustBeRedesignated, let playerIn {
                            captainPicker(
                                team: team,
                                set: set,
                                config: config,
                                playerOut: playerOut,
                                playerIn: playerIn
                            )
                        }
                    }
                }
                .padding()
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .shankioScreen()
            .navigationTitle("Substitution")
            .navigationBarTitleDisplayMode(.inline)
            .onAppear { team = initialTeam }
            .onChange(of: playerIn) { _, newValue in
                if captainMustBeRedesignated {
                    captainChoice = newValue
                }
            }
            .onChange(of: playerOut) { _, _ in
                captainChoice = playerIn
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Close") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Apply") {
                        if let playerOut, let playerIn {
                            controller.substitute(
                                team: team,
                                playerOut: playerOut,
                                playerIn: playerIn,
                                newCaptainId: captainMustBeRedesignated ? (captainChoice ?? playerIn) : nil
                            )
                            dismiss()
                        }
                    }
                    .disabled(playerOut == nil || playerIn == nil || (captainMustBeRedesignated && (captainChoice ?? playerIn) == nil))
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

    private var captainMustBeRedesignated: Bool {
        guard let playerOut, let playerIn, let set = controller.state?.currentSet else { return false }
        let teamCaptain = controller.config?.team(team).staff.captainId
        var onCourt = Set(set.lineup(for: team).slots)
        onCourt.remove(playerOut)
        onCourt.insert(playerIn)
        if let teamCaptain, onCourt.contains(teamCaptain) {
            return false
        }
        return playerOut == controller.state?.captain(for: team)
    }

    private func captainPicker(
        team: TeamSide,
        set: SetState,
        config: MatchConfig,
        playerOut: UUID?,
        playerIn: UUID
    ) -> some View {
        let candidates = captainCandidates(team: team, set: set, config: config, playerOut: playerOut, playerIn: playerIn)
        return VStack(alignment: .leading, spacing: 8) {
            Text("Game captain")
                .font(.caption.weight(.bold))
                .foregroundStyle(ShankioTheme.textSecondary)
            Picker("Game captain", selection: Binding(
                get: { captainChoice ?? playerIn },
                set: { captainChoice = $0 }
            )) {
                ForEach(candidates) { player in
                    Text(player.shortLabel).tag(player.id)
                }
            }
            .pickerStyle(.menu)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .background(Color.white.opacity(0.04), in: RoundedRectangle(cornerRadius: 12))
        }
    }

    private func captainCandidates(
        team: TeamSide,
        set: SetState,
        config: MatchConfig,
        playerOut: UUID?,
        playerIn: UUID
    ) -> [Player] {
        set.lineup(for: team).slots.compactMap { id in
            let resolved = id == playerOut ? playerIn : id
            return config.player(id: resolved)
        }
        .filter { !$0.isLibero }
    }

    private func substitutionCourt(team: Team, lineup: RotationLineup, highlightedZone: Int?, captainId: UUID?) -> some View {
        VStack(spacing: 8) {
            Text("NET")
                .font(.caption2.weight(.semibold))
                .foregroundStyle(ShankioTheme.textSecondary)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 4)
                .background(Color.white.opacity(0.06), in: Capsule())

            VStack(spacing: 8) {
                HStack(spacing: 8) {
                    zoneBox(4, team: team, lineup: lineup, highlighted: highlightedZone == 4, captainId: captainId)
                    zoneBox(3, team: team, lineup: lineup, highlighted: highlightedZone == 3, captainId: captainId)
                    zoneBox(2, team: team, lineup: lineup, highlighted: highlightedZone == 2, captainId: captainId)
                }
                HStack(spacing: 8) {
                    zoneBox(5, team: team, lineup: lineup, highlighted: highlightedZone == 5, captainId: captainId)
                    zoneBox(6, team: team, lineup: lineup, highlighted: highlightedZone == 6, captainId: captainId)
                    zoneBox(1, team: team, lineup: lineup, highlighted: highlightedZone == 1, captainId: captainId)
                }
            }
            .padding(10)
            .background(ShankioTheme.surfaceRaised, in: RoundedRectangle(cornerRadius: 16))
        }
    }

    private func zoneBox(_ zone: Int, team: Team, lineup: RotationLineup, highlighted: Bool, captainId: UUID?) -> some View {
        let playerId = lineup.player(inZone: zone)
        let player = team.player(id: playerId)
        let canSelect = player?.isLibero != true
        let isCaptain = playerId == captainId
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
            .overlay(alignment: .topTrailing) {
                if isCaptain {
                    CaptainMarkView()
                        .padding(.top, 8)
                        .padding(.trailing, 8)
                }
            }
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
    @State private var isPlayer = true
    @State private var playerId: UUID?
    @State private var otherTarget: NonPlayerSanction?

    private var canLog: Bool {
        if isPlayer {
            return playerId != nil
        }
        return otherTarget != nil
    }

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
                Toggle("Player", isOn: $isPlayer)
                if isPlayer, let config = controller.config {
                    Picker("Player", selection: $playerId) {
                        Text("Select").tag(Optional<UUID>.none)
                        ForEach(config.team(team).players) { player in
                            Text(player.shortLabel).tag(Optional(player.id))
                        }
                    }
                } else if !isPlayer {
                    Picker("Recipient", selection: $otherTarget) {
                        Text("Select").tag(Optional<NonPlayerSanction>.none)
                        ForEach(NonPlayerSanction.allCases) { option in
                            Text(option.title).tag(Optional(option))
                        }
                    }
                }
            }
            .navigationTitle("Sanction")
            .onChange(of: team) { _, _ in
                playerId = nil
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Close") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Log") {
                        guard let target = selectedTarget else { return }
                        controller.sanction(team: team, card: card, target: target)
                        dismiss()
                    }
                    .disabled(!canLog)
                }
            }
        }
    }

    private var selectedTarget: SanctionTarget? {
        if isPlayer, let playerId {
            return .player(playerId)
        }
        return otherTarget?.sanctionTarget
    }
}

struct RemarksSheet: View {
    @Bindable var controller: MatchController
    @Environment(\.dismiss) private var dismiss
    @State private var remarks = ""

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 12) {
                Text("Up to 7 lines, matching the remarks rows on the scoresheet.")
                    .font(.subheadline)
                    .foregroundStyle(ShankioTheme.textSecondary)
                TextEditor(text: $remarks)
                    .scrollContentBackground(.hidden)
                    .padding(8)
                    .background(ShankioTheme.surfaceRaised, in: RoundedRectangle(cornerRadius: 10))
                    .onChange(of: remarks) { _, value in
                        let clamped = ScoresheetRemarks.clamped(value)
                        if clamped != value {
                            remarks = clamped
                        }
                    }
                Text("\(lineCount) / \(ScoresheetRemarks.maxLines) lines")
                    .font(.footnote)
                    .foregroundStyle(ShankioTheme.textSecondary)
                Spacer()
            }
            .padding()
            .dismissKeyboardOnOutsideTap()
            .shankioScreen()
            .navigationTitle("Remarks")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        controller.updateRemarks(remarks)
                        dismiss()
                    }
                    .fontWeight(.semibold)
                }
            }
            .onAppear {
                remarks = ScoresheetRemarks.clamped(controller.config?.remarks ?? "")
            }
        }
    }

    private var lineCount: Int {
        remarks.split(separator: "\n", omittingEmptySubsequences: false).count
    }
}

struct MatchLogView: View {
    @Bindable var controller: MatchController
    @Environment(\.dismiss) private var dismiss
    @State private var filter = "All"
    @State private var pendingDelete: ScoresheetRow?

    var body: some View {
        let rows = controller.session.map { ScoresheetExporter.rows(config: $0.config, events: $0.events) } ?? []
        let filtered = Array(rows.filter { filter == "All" || $0.eventType == filter }.reversed())
        List(filtered) { row in
            MatchLogRow(
                row: row,
                allowsClickToDelete: allowsClickToDelete,
                onRequestDelete: { pendingDelete = row },
                onDelete: { controller.deleteLogEvent(row.id) }
            )
            .listRowInsets(EdgeInsets(top: 8, leading: 16, bottom: 8, trailing: 16))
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
        .confirmationDialog(
            "Delete this log entry?",
            isPresented: Binding(
                get: { pendingDelete != nil },
                set: { if !$0 { pendingDelete = nil } }
            ),
            titleVisibility: .visible
        ) {
            Button("Delete", role: .destructive) {
                if let pendingDelete {
                    controller.deleteLogEvent(pendingDelete.id)
                }
                pendingDelete = nil
            }
            Button("Cancel", role: .cancel) {
                pendingDelete = nil
            }
        } message: {
            if let pendingDelete {
                Text("Set \(pendingDelete.setIndex) · \(pendingDelete.detail)")
            }
        }
    }

    private var allowsClickToDelete: Bool {
        DeviceKind.isLaptop
    }
}

private struct MatchLogRow: View {
    let row: ScoresheetRow
    var allowsClickToDelete: Bool
    var onRequestDelete: () -> Void
    var onDelete: () -> Void

    @State private var offset: CGFloat = 0
    @State private var dragStart: CGFloat = 0
    private let actionWidth: CGFloat = 64

    var body: some View {
        ZStack(alignment: .trailing) {
            if row.isDeletable {
                Button(action: onDelete) {
                    Image(systemName: "trash")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(.white)
                        .frame(width: actionWidth)
                        .frame(maxHeight: .infinity)
                        .background(Color.red)
                        .clipShape(RoundedRectangle(cornerRadius: 2, style: .continuous))
                }
                .buttonStyle(.plain)
                .opacity(offset < 0 ? 1 : 0)
            }

            rowContent
                .offset(x: offset)
                .gesture(swipeGesture, including: row.isDeletable ? .all : .none)
        }
        .clipped()
    }

    private var rowContent: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Set \(row.setIndex) · \(row.eventType)")
                .font(.headline)
            Text("\(row.homeScore)–\(row.awayScore)  \(row.detail)")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 4)
        .background(Color(uiColor: .secondarySystemGroupedBackground))
        .contentShape(Rectangle())
        .onTapGesture {
            if offset < 0 {
                closeSwipe()
            } else if row.isDeletable && allowsClickToDelete {
                onRequestDelete()
            }
        }
    }

    private var swipeGesture: some Gesture {
        DragGesture(minimumDistance: 16, coordinateSpace: .local)
            .onChanged { value in
                guard abs(value.translation.width) > abs(value.translation.height) else { return }
                offset = min(0, max(-actionWidth, dragStart + value.translation.width))
            }
            .onEnded { value in
                let shouldOpen = offset < -actionWidth / 2 || value.predictedEndTranslation.width < -actionWidth
                withAnimation(.easeOut(duration: 0.15)) {
                    offset = shouldOpen ? -actionWidth : 0
                    dragStart = offset
                }
            }
    }

    private func closeSwipe() {
        withAnimation(.easeOut(duration: 0.15)) {
            offset = 0
            dragStart = 0
        }
    }
}
