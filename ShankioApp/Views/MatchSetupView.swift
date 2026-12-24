import SwiftUI
import ShankioCore

struct MatchSetupView: View {
    @Bindable var controller: MatchController
    var isPad: Bool
    var mode: AppMode
    @Binding var path: NavigationPath

    @State private var step: SetupStep = .teams
    @State private var competitionName = ""
    @State private var category: MatchCategory?
    @State private var homeName = ""
    @State private var awayName = ""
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
    @State private var previewDocument: ExportedDocument?
    @State private var previewError: String?

    var body: some View {
        VStack(spacing: 0) {
            stepHeader
            if step == .approval {
                approvalPage
                    .id(step)
            } else if step == .teams {
                teamsPage
                    .id(step)
            } else {
                Form {
                    stepContent
                    if let currentIssue {
                        Section {
                            Text(currentIssue)
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                .scrollContentBackground(.hidden)
                .id(step)
            }
            stepControls
        }
        .shankioScreen()
        .dismissKeyboardOnOutsideTap()
        .navigationTitle(navigationTitle)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    previewScoresheet()
                } label: {
                    Image(systemName: "eye")
                }
                .accessibilityLabel("Preview scoresheet")
            }
        }
        .sheet(item: $previewDocument) { document in
            DocumentPreviewSheet(document: document) {
                previewDocument = nil
            }
        }
        .alert("Preview failed", isPresented: Binding(
            get: { previewError != nil },
            set: { if !$0 { previewError = nil } }
        )) {
            Button("OK", role: .cancel) { previewError = nil }
        } message: {
            Text(previewError ?? "The scoresheet could not be prepared.")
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
        .onChange(of: homeName) { oldName, newName in
            syncAutoCode(from: oldName, to: newName, code: $homeCode)
        }
        .onChange(of: awayName) { oldName, newName in
            syncAutoCode(from: oldName, to: newName, code: $awayCode)
        }
    }

    private var visibleSteps: [SetupStep] {
        requiresScoresheetApproval ? SetupStep.allCases : [.teams, .home, .away]
    }

    private var stepHeader: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Step \(stepIndex + 1) of \(visibleSteps.count)")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(ShankioTheme.textSecondary)
            HStack(spacing: 6) {
                ForEach(visibleSteps) { item in
                    Capsule()
                        .fill(item.rawValue <= step.rawValue ? ShankioTheme.amber : ShankioTheme.surfaceRaised)
                        .frame(height: 6)
                }
            }
            Text("* Required")
                .font(.footnote)
                .foregroundStyle(ShankioTheme.textSecondary)
        }
        .padding(.horizontal)
        .padding(.top, 12)
        .padding(.bottom, 8)
    }

    @ViewBuilder
    private var stepContent: some View {
        switch step {
        case .teams:
            EmptyView()
        case .home:
            teamRosterSection(title: "Home team: \(homeLabel)", players: $homePlayers)
            teamStaffSection(title: "Home team: \(homeLabel) staff", players: homePlayers, staff: $homeStaff)
        case .away:
            teamRosterSection(title: "Away team: \(awayLabel)", players: $awayPlayers)
            teamStaffSection(title: "Away team: \(awayLabel) staff", players: awayPlayers, staff: $awayStaff)
        case .officials:
            officialsStep
        case .approval:
            EmptyView()
        }
    }

    private var teamsPage: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                setupCard(title: "Match") {
                    twoColumns {
                        labeledField("Name of the Competition", text: $competitionName, required: true)
                    } right: {
                        categoryPicker
                    }
                }

                HStack(alignment: .top, spacing: 16) {
                    setupCard(title: "Home Team") {
                        teamNameAndCode(name: $homeName, code: $homeCode)
                    }
                    setupCard(title: "Away Team") {
                        teamNameAndCode(name: $awayName, code: $awayCode)
                    }
                }

                setupCard(title: "Format") {
                    twoColumns {
                        Toggle("Beach rules", isOn: $beach)
                    } right: {
                        Toggle("Best of 5", isOn: $bestOfFive)
                            .disabled(beach)
                    }
                    if !beach {
                        twoColumns {
                            Picker("Substitutions per set", selection: $substitutions) {
                                Text("6 · FIVB 2025–28").tag(6)
                                Text("8 · 2026 test").tag(8)
                            }
                        } right: {
                            Toggle("Allow libero serving (domestic)", isOn: $liberoServing)
                        }
                    }
                }

                if let currentIssue {
                    Text(currentIssue)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .padding()
        }
    }

    private func setupCard<Content: View>(title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(ShankioTheme.textSecondary)
            VStack(alignment: .leading, spacing: 12) {
                content()
            }
            .padding()
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(ShankioTheme.surface, in: RoundedRectangle(cornerRadius: 12))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var officialsStep: some View {
        Section("Officials") {
            twoColumns {
                labeledField("1st referee", text: $officials.firstReferee, required: true)
            } right: {
                labeledField("2nd referee", text: $officials.secondReferee)
            }
            twoColumns {
                labeledField("Scorer", text: $officials.scorer, required: true)
            } right: {
                labeledField("Assistant scorer", text: $officials.assistantScorer)
            }
            twoColumns {
                labeledField("Line judge 1", text: $officials.lineJudge1)
            } right: {
                labeledField("Line judge 2", text: $officials.lineJudge2)
            }
            twoColumns {
                labeledField("Line judge 3", text: $officials.lineJudge3)
            } right: {
                labeledField("Line judge 4", text: $officials.lineJudge4)
            }
        }
    }

    private var approvalPage: some View {
        VStack(spacing: 0) {
            RosterApprovalStepView(
                config: draftConfig(),
                homeLabel: homeLabel,
                awayLabel: awayLabel,
                homeStaff: $homeStaff,
                awayStaff: $awayStaff
            )
            if let currentIssue {
                Text(currentIssue)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal)
                    .padding(.bottom, 8)
            }
        }
    }

    private var stepControls: some View {
        HStack(spacing: 12) {
            Button("Back") { goBack() }
                .buttonStyle(.bordered)
                .frame(maxWidth: .infinity, minHeight: 52)
                .disabled(stepIndex == 0)

            Button(isLastStep ? "Start" : "Next") {
                if isLastStep {
                    start()
                } else {
                    goNext()
                }
            }
            .buttonStyle(.borderedProminent)
            .tint(ShankioTheme.amber)
            .frame(maxWidth: .infinity, minHeight: 52)
            .disabled(isLastStep ? !canStart : currentIssue != nil)
        }
        .padding()
    }

    private func teamRosterSection(title: String, players: Binding<[Player]>) -> some View {
        Section {
            ForEach(0..<8, id: \.self) { row in
                let left = row * 2
                let right = left + 1
                twoColumns {
                    playerRow(players[left], placeholder: rosterPlaceholder(left), required: left < 6)
                } right: {
                    playerRow(players[right], placeholder: rosterPlaceholder(right), required: right < 6)
                }
            }
        } header: {
            Text(title)
        } footer: {
            Text("Players 1–6 are required *. Players 7–14 and liberos are optional. Shirt number and name are required for every filled row.")
        }
    }

    private func rosterPlaceholder(_ index: Int) -> String {
        index < 14 ? "Player \(index + 1)" : "Libero \(index - 13)"
    }

    private func playerRow(_ player: Binding<Player>, placeholder: String, required: Bool) -> some View {
        let nameRequired = required || player.wrappedValue.jerseyNumber > 0
        return VStack(alignment: .leading, spacing: 6) {
            if required {
                requiredLabel(placeholder)
                    .font(.caption.weight(.semibold))
            } else {
                Text(placeholder)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
            }
            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    if required {
                        requiredLabel("Shirt")
                            .font(.caption2)
                    } else {
                        Text("Shirt")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                    TextField("No.", text: jerseyText(player))
                        .keyboardType(.numberPad)
                        .frame(width: 52)
                }
                VStack(alignment: .leading, spacing: 4) {
                    if nameRequired {
                        requiredLabel("Name")
                            .font(.caption2)
                    } else {
                        Text("Name")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                    TextField("Player name", text: player.displayName)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
        .padding(.vertical, 4)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func teamStaffSection(title: String, players: [Player], staff: Binding<TeamStaff>) -> some View {
        Section(title) {
            twoColumns {
                captainPicker(players: players, staff: staff)
            } right: {
                labeledField("Team coach", text: staff.coach, required: requiresScoresheetApproval)
            }
            twoColumns {
                labeledField("Assistant coach 1", text: staff.assistantCoach1)
            } right: {
                labeledField("Assistant coach 2", text: staff.assistantCoach2)
            }
            twoColumns {
                labeledField("Team therapist", text: staff.therapist)
            } right: {
                labeledField("Team medical doctor", text: staff.medicalDoctor)
            }
        }
    }

    private func captainPicker(players: [Player], staff: Binding<TeamStaff>) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            if requiresScoresheetApproval {
                requiredLabel("Team captain")
            } else {
                Text("Team captain")
            }
            Picker("Team captain", selection: staff.captainId) {
                Text("Select captain").tag(Optional<UUID>.none)
                ForEach(filledPlayers(players)) { player in
                    Text(captainLabel(player)).tag(Optional(player.id))
                }
            }
            .labelsHidden()
            .pickerStyle(.menu)
        }
        .padding(.vertical, 2)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func twoColumns<Left: View, Right: View>(
        @ViewBuilder left: () -> Left,
        @ViewBuilder right: () -> Right
    ) -> some View {
        HStack(alignment: .top, spacing: 14) {
            left()
                .frame(maxWidth: .infinity, alignment: .leading)
            columnDivider
            right()
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func teamNameAndCode(name: Binding<String>, code: Binding<String>) -> some View {
        HStack(alignment: .top, spacing: 14) {
            labeledField("Name", text: name, required: true)
            columnDivider
            labeledCodeField("Code", text: code)
                .frame(width: 72, alignment: .leading)
        }
    }

    private var columnDivider: some View {
        Rectangle()
            .fill(Color.white.opacity(0.28))
            .frame(width: 1.5)
            .padding(.vertical, 2)
    }

    private func labeledField(_ title: String, text: Binding<String>, required: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            if required {
                requiredLabel(title)
            } else {
                Text(title)
            }
            TextField(title, text: text)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.vertical, 2)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func labeledCodeField(_ title: String, text: Binding<String>) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            requiredLabel(title)
            TextField("ABC", text: text)
                .textInputAutocapitalization(.characters)
                .autocorrectionDisabled()
                .onChange(of: text.wrappedValue) { _, value in
                    text.wrappedValue = sanitizedCode(value)
                }
        }
        .padding(.vertical, 2)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var categoryPicker: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Men / Women / Mixed")
            Picker("Men / Women / Mixed", selection: $category) {
                Text("Not selected").tag(Optional<MatchCategory>.none)
                ForEach(MatchCategory.allCases) { item in
                    Text(item.title).tag(Optional(item))
                }
            }
            .labelsHidden()
            .pickerStyle(.menu)
        }
        .padding(.vertical, 2)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func requiredLabel(_ title: String) -> some View {
        HStack(spacing: 2) {
            Text(title)
            Text("*")
                .foregroundStyle(ShankioTheme.amber)
        }
    }

    private var requiresScoresheetApproval: Bool {
        isPad && mode == .scorekeeper
    }

    private var canStart: Bool {
        setupIssue == nil
    }

    private var currentIssue: String? {
        switch step {
        case .teams:
            return teamsIssue
        case .home:
            if let issue = rosterIssue(homePlayers, team: homeLabel) { return issue }
            if requiresScoresheetApproval { return staffIssue(homeStaff, team: homeLabel) }
            return nil
        case .away:
            if let issue = rosterIssue(awayPlayers, team: awayLabel) { return issue }
            if requiresScoresheetApproval { return staffIssue(awayStaff, team: awayLabel) }
            return nil
        case .officials:
            return officialsIssue
        case .approval:
            return setupIssue
        }
    }

    private var teamsIssue: String? {
        if competitionName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return "Enter the name of the competition."
        }
        if homeName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return "Enter the home team name."
        }
        if !Team.isValidCode(homeCode) {
            return "Home team needs a 3-character code."
        }
        if awayName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return "Enter the away team name."
        }
        if !Team.isValidCode(awayCode) {
            return "Away team needs a 3-character code."
        }
        if normalizedTeamName(homeName) == normalizedTeamName(awayName) {
            return "Home and away team names must be unique."
        }
        if sanitizedCode(homeCode) == sanitizedCode(awayCode) {
            return "Home and away team codes must be unique."
        }
        return nil
    }

    private var setupIssue: String? {
        if let issue = teamsIssue { return issue }
        if let issue = rosterIssue(homePlayers, team: homeLabel) { return issue }
        if let issue = rosterIssue(awayPlayers, team: awayLabel) { return issue }
        if requiresScoresheetApproval {
            if let issue = staffIssue(homeStaff, team: homeLabel) { return issue }
            if let issue = staffIssue(awayStaff, team: awayLabel) { return issue }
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

    private var navigationTitle: String {
        switch step {
        case .home: return "Home team: \(homeLabel)"
        case .away: return "Away team: \(awayLabel)"
        default: return step.title
        }
    }

    private var homeLabel: String {
        let name = homeName.trimmingCharacters(in: .whitespacesAndNewlines)
        return name.isEmpty ? "Home" : name
    }

    private var awayLabel: String {
        let name = awayName.trimmingCharacters(in: .whitespacesAndNewlines)
        return name.isEmpty ? "Away" : name
    }

    private var stepIndex: Int {
        visibleSteps.firstIndex(of: step) ?? 0
    }

    private var isLastStep: Bool {
        stepIndex == visibleSteps.count - 1
    }

    private func goBack() {
        guard stepIndex > 0 else { return }
        Keyboard.dismiss()
        step = visibleSteps[stepIndex - 1]
    }

    private func goNext() {
        guard currentIssue == nil, stepIndex + 1 < visibleSteps.count else { return }
        Keyboard.dismiss()
        step = visibleSteps[stepIndex + 1]
    }

    private func rosterIssue(_ players: [Player], team: String) -> String? {
        for index in 0..<6 {
            let player = players[index]
            if player.jerseyNumber <= 0 {
                return "\(team) player \(index + 1) needs a shirt number."
            }
            if player.displayName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                return "\(team) player \(index + 1) needs a name."
            }
        }
        let filled = filledPlayers(players)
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
            return "Select the \(team) team captain."
        }
        if staff.coach.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return "Enter the \(team) team coach."
        }
        return nil
    }

    private func previewScoresheet() {
        Keyboard.dismiss()
        previewError = nil
        do {
            let url = try PDFExporter.writePDF(config: draftConfig(), events: [])
            guard FileManager.default.fileExists(atPath: url.path) else {
                previewError = "PDF file was not created."
                return
            }
            previewDocument = ExportedDocument(url: url, title: url.deletingPathExtension().lastPathComponent)
        } catch {
            previewError = "PDF preview failed: \(error.localizedDescription)"
        }
    }

    private func start() {
        controller.startNewMatch(config: draftConfig())
        path.append(MatchRoute.live)
    }

    private func draftConfig() -> MatchConfig {
        MatchConfig(
            home: Team(
                name: homeName.trimmingCharacters(in: .whitespacesAndNewlines),
                code: homeCode,
                colorHex: "3B82F6",
                players: filledPlayers(homePlayers),
                staff: homeStaff
            ),
            away: Team(
                name: awayName.trimmingCharacters(in: .whitespacesAndNewlines),
                code: awayCode,
                colorHex: "EF4444",
                players: filledPlayers(awayPlayers),
                staff: awayStaff
            ),
            preset: resolvedPreset(),
            officials: officials,
            competitionName: competitionName.trimmingCharacters(in: .whitespacesAndNewlines),
            category: category
        )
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

    private func autoCode(from name: String) -> String {
        String(name.uppercased().filter(\.isLetter).prefix(3))
    }

    private func syncAutoCode(from oldName: String, to newName: String, code: Binding<String>) {
        let current = sanitizedCode(code.wrappedValue)
        if current.isEmpty || current == autoCode(from: oldName) {
            code.wrappedValue = autoCode(from: newName)
        }
    }

    private func normalizedTeamName(_ name: String) -> String {
        name.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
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
        var players = (0..<14).map { _ in Player(jerseyNumber: 0, displayName: "") }
        players.append(Player(jerseyNumber: 0, displayName: "", isLibero: true))
        players.append(Player(jerseyNumber: 0, displayName: "", isLibero: true))
        return players
    }
}

private enum SetupStep: Int, CaseIterable, Identifiable {
    case teams
    case home
    case away
    case officials
    case approval

    var id: Int { rawValue }

    var title: String {
        switch self {
        case .teams: return "Teams"
        case .home: return "Home team"
        case .away: return "Away team"
        case .officials: return "Officials"
        case .approval: return "Approval"
        }
    }
}
