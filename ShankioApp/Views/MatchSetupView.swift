import SwiftUI
import ShankioCore

struct MatchSetupView: View {
    @Bindable var controller: MatchController
    var isPad: Bool
    var mode: AppMode
    @Binding var path: NavigationPath

    @State private var homeName = "Home"
    @State private var awayName = "Away"
    @State private var homeCode = ""
    @State private var awayCode = ""
    @State private var homePlayers = MatchSetupView.emptyRoster()
    @State private var awayPlayers = MatchSetupView.emptyRoster()
    @State private var homeStaff = TeamStaff()
    @State private var awayStaff = TeamStaff()
    @State private var officials = MatchOfficials()
    @State private var presetID = RulePreset.fivbIndoorBO5_6Subs.id
    @State private var substitutions = 6
    @State private var bestOfFive = true
    @State private var beach = false
    @State private var liberoServing = false
    @State private var homeStartsLeft = true
    @State private var approvalRole: RosterApprovalRole?

    var body: some View {
        Form {
            Section("Teams") {
                TextField("Home team", text: $homeName)
                TextField("Home code", text: $homeCode)
                    .textInputAutocapitalization(.characters)
                    .autocorrectionDisabled()
                    .onChange(of: homeCode) { _, value in
                        homeCode = sanitizedCode(value)
                    }
                TextField("Away team", text: $awayName)
                TextField("Away code", text: $awayCode)
                    .textInputAutocapitalization(.characters)
                    .autocorrectionDisabled()
                    .onChange(of: awayCode) { _, value in
                        awayCode = sanitizedCode(value)
                    }
                if !codesAreValid {
                    Text("Each team needs a 3-character code.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                Toggle("Home starts on the left", isOn: $homeStartsLeft)
            }

            Section("Format") {
                Toggle("Beach rules", isOn: $beach)
                Toggle("Best of 5", isOn: $bestOfFive)
                    .disabled(beach)
                if !beach {
                    Picker("Substitutions per set", selection: $substitutions) {
                        Text("6 · FIVB 2025–28").tag(6)
                        Text("8 · 2026 test").tag(8)
                    }
                    Toggle("Allow libero serving (domestic)", isOn: $liberoServing)
                }
            }

            teamRosterSection(title: "Home roster", players: $homePlayers)
            teamStaffSection(title: "Home team staff", players: homePlayers, staff: $homeStaff)
            teamRosterSection(title: "Away roster", players: $awayPlayers)
            teamStaffSection(title: "Away team staff", players: awayPlayers, staff: $awayStaff)

            Section("Officials") {
                TextField("1st referee", text: $officials.firstReferee)
                TextField("2nd referee", text: $officials.secondReferee)
                TextField("Scorer", text: $officials.scorer)
                TextField("Assistant scorer", text: $officials.assistantScorer)
                TextField("Line judge 1", text: $officials.lineJudge1)
                TextField("Line judge 2", text: $officials.lineJudge2)
                TextField("Line judge 3", text: $officials.lineJudge3)
                TextField("Line judge 4", text: $officials.lineJudge4)
            }

            if requiresScoresheetApproval {
                Section("Approval") {
                    approvalButton("Home captain", role: .homeCaptain, signed: homeStaff.captainSignaturePNG != nil)
                    approvalButton("Home coach", role: .homeCoach, signed: homeStaff.coachSignaturePNG != nil)
                    approvalButton("Away captain", role: .awayCaptain, signed: awayStaff.captainSignaturePNG != nil)
                    approvalButton("Away coach", role: .awayCoach, signed: awayStaff.coachSignaturePNG != nil)
                    if !approvalReady {
                        Text(approvalHint)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                }
            }

            if let setupIssue {
                Section {
                    Text(setupIssue)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .scrollContentBackground(.hidden)
        .shankioScreen()
        .navigationTitle("Match setup")
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button("Start") { start() }
                    .fontWeight(.semibold)
                    .disabled(!canStart)
            }
        }
        .onChange(of: beach) { _, isBeach in
            if isBeach {
                bestOfFive = false
            }
        }
        .onChange(of: homePlayers) { _, _ in
            homeStaff.captainSignaturePNG = nil
            homeStaff.coachSignaturePNG = nil
            if let captainId = homeStaff.captainId, !filledPlayers(homePlayers).contains(where: { $0.id == captainId }) {
                homeStaff.captainId = nil
            }
        }
        .onChange(of: awayPlayers) { _, _ in
            awayStaff.captainSignaturePNG = nil
            awayStaff.coachSignaturePNG = nil
            if let captainId = awayStaff.captainId, !filledPlayers(awayPlayers).contains(where: { $0.id == captainId }) {
                awayStaff.captainId = nil
            }
        }
        .onChange(of: homeStaff.coach) { _, _ in
            homeStaff.coachSignaturePNG = nil
        }
        .onChange(of: awayStaff.coach) { _, _ in
            awayStaff.coachSignaturePNG = nil
        }
        .onChange(of: officials) { _, _ in
            homeStaff.captainSignaturePNG = nil
            homeStaff.coachSignaturePNG = nil
            awayStaff.captainSignaturePNG = nil
            awayStaff.coachSignaturePNG = nil
        }
        .sheet(item: $approvalRole) { role in
            RosterApprovalView(role: role, config: draftConfig()) { signature in
                applySignature(signature, for: role)
            }
        }
    }

    private func teamRosterSection(title: String, players: Binding<[Player]>) -> some View {
        Section(title) {
            ForEach(0..<12, id: \.self) { index in
                playerRow(players[index], placeholder: "Player \(index + 1)")
            }
            ForEach(12..<14, id: \.self) { index in
                playerRow(players[index], placeholder: "Libero \(index - 11)")
            }
        }
    }

    private func playerRow(_ player: Binding<Player>, placeholder: String) -> some View {
        HStack {
            TextField("#", text: jerseyText(player))
                .frame(width: 52)
                .keyboardType(.numberPad)
            TextField(placeholder, text: player.displayName)
        }
    }

    private func teamStaffSection(title: String, players: [Player], staff: Binding<TeamStaff>) -> some View {
        Section(title) {
            Picker("Team captain", selection: staff.captainId) {
                Text("Select captain").tag(Optional<UUID>.none)
                ForEach(filledPlayers(players)) { player in
                    Text(captainLabel(player)).tag(Optional(player.id))
                }
            }
            TextField("Team coach", text: staff.coach)
            TextField("Assistant coach 1", text: staff.assistantCoach1)
            TextField("Assistant coach 2", text: staff.assistantCoach2)
            TextField("Team therapist", text: staff.therapist)
            TextField("Team medical doctor", text: staff.medicalDoctor)
        }
    }

    private func approvalButton(_ title: String, role: RosterApprovalRole, signed: Bool) -> some View {
        Button {
            approvalRole = role
        } label: {
            HStack {
                Text(title)
                Spacer()
                Text(signed ? "Signed" : "Approve")
                    .foregroundStyle(signed ? ShankioTheme.success : ShankioTheme.amber)
            }
        }
        .disabled(!approvalReady)
    }

    private var requiresScoresheetApproval: Bool {
        isPad && mode == .scorekeeper
    }

    private var codesAreValid: Bool {
        Team.isValidCode(homeCode) && Team.isValidCode(awayCode)
    }

    private var canStart: Bool {
        setupIssue == nil
    }

    private var approvalReady: Bool {
        codesAreValid
            && rosterIssue(homePlayers, team: "Home") == nil
            && rosterIssue(awayPlayers, team: "Away") == nil
            && staffIssue(homeStaff, team: "Home") == nil
            && staffIssue(awayStaff, team: "Away") == nil
            && officialsIssue == nil
    }

    private var setupIssue: String? {
        if !codesAreValid { return "Each team needs a 3-character code." }
        if let issue = rosterIssue(homePlayers, team: "Home") { return issue }
        if let issue = rosterIssue(awayPlayers, team: "Away") { return issue }
        if requiresScoresheetApproval {
            if let issue = staffIssue(homeStaff, team: "Home") { return issue }
            if let issue = staffIssue(awayStaff, team: "Away") { return issue }
            if let issue = officialsIssue { return issue }
            if homeStaff.captainSignaturePNG == nil || homeStaff.coachSignaturePNG == nil
                || awayStaff.captainSignaturePNG == nil || awayStaff.coachSignaturePNG == nil {
                return "Home and away captains and coaches must approve the scoresheet."
            }
        }
        return nil
    }

    private var officialsIssue: String? {
        if officials.firstReferee.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return "Enter the 1st referee."
        }
        if officials.scorer.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return "Enter the scorer."
        }
        return nil
    }

    private var approvalHint: String {
        setupIssue ?? "Fill the required roster, captain, coach, 1st referee, and scorer before approval."
    }

    private func rosterIssue(_ players: [Player], team: String) -> String? {
        let filled = filledPlayers(players)
        let regulars = filled.filter { !$0.isLibero }
        if regulars.count < 6 {
            return "\(team) needs at least 6 players with shirt numbers."
        }
        let jerseys = filled.map(\.jerseyNumber)
        if Set(jerseys).count != jerseys.count {
            return "\(team) shirt numbers must be unique."
        }
        if filled.contains(where: { $0.displayName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }) {
            return "\(team) needs a name for every filled shirt number."
        }
        return nil
    }

    private func staffIssue(_ staff: TeamStaff, team: String) -> String? {
        if staff.captainId == nil {
            return "Select the \(team.lowercased()) team captain."
        }
        if staff.coach.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return "Enter the \(team.lowercased()) team coach."
        }
        return nil
    }

    private func start() {
        controller.startNewMatch(config: draftConfig())
        path.append(MatchRoute.live)
    }

    private func draftConfig() -> MatchConfig {
        MatchConfig(
            home: Team(
                name: homeName,
                code: homeCode,
                colorHex: "3B82F6",
                players: filledPlayers(homePlayers),
                staff: homeStaff
            ),
            away: Team(
                name: awayName,
                code: awayCode,
                colorHex: "EF4444",
                players: filledPlayers(awayPlayers),
                staff: awayStaff
            ),
            preset: resolvedPreset(),
            homeStartsOn: homeStartsLeft ? .left : .right,
            officials: officials
        )
    }

    private func applySignature(_ data: Data, for role: RosterApprovalRole) {
        switch role {
        case .homeCaptain: homeStaff.captainSignaturePNG = data
        case .homeCoach: homeStaff.coachSignaturePNG = data
        case .awayCaptain: awayStaff.captainSignaturePNG = data
        case .awayCoach: awayStaff.coachSignaturePNG = data
        }
    }

    private func filledPlayers(_ players: [Player]) -> [Player] {
        players.filter(\.isFilled)
    }

    private func captainLabel(_ player: Player) -> String {
        let role = player.isLibero ? "Libero" : "Player"
        if player.displayName.isEmpty {
            return "\(role) #\(player.jerseyNumber)"
        }
        return "\(role) #\(player.jerseyNumber) \(player.displayName)"
    }

    private func jerseyText(_ player: Binding<Player>) -> Binding<String> {
        Binding(
            get: {
                player.wrappedValue.jerseyNumber > 0 ? String(player.wrappedValue.jerseyNumber) : ""
            },
            set: { value in
                let digits = String(value.filter(\.isNumber).prefix(2))
                player.wrappedValue.jerseyNumber = Int(digits) ?? 0
            }
        )
    }

    private func sanitizedCode(_ value: String) -> String {
        String(value.uppercased().filter { $0.isLetter || $0.isNumber }.prefix(3))
    }

    private func resolvedPreset() -> RulePreset {
        if beach { return .fivbBeachBO3 }
        var preset = bestOfFive
            ? (substitutions == 8 ? RulePreset.fivbIndoorBO5_8Subs : RulePreset.fivbIndoorBO5_6Subs)
            : RulePreset.fivbIndoorBO3
        preset.substitutionsPerSet = substitutions
        preset.liberoServingAllowed = liberoServing
        preset.setsToWin = bestOfFive ? 3 : 2
        return preset
    }

    static func emptyRoster() -> [Player] {
        var players = (0..<12).map { _ in Player(jerseyNumber: 0, displayName: "") }
        players.append(Player(jerseyNumber: 0, displayName: "", isLibero: true))
        players.append(Player(jerseyNumber: 0, displayName: "", isLibero: true))
        return players
    }
}
