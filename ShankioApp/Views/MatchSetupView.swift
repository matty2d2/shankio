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
    @State private var homePlayers = MatchSetupView.defaultRoster(start: 1)
    @State private var awayPlayers = MatchSetupView.defaultRoster(start: 1)
    @State private var presetID = RulePreset.fivbIndoorBO5_6Subs.id
    @State private var substitutions = 6
    @State private var bestOfFive = true
    @State private var beach = false
    @State private var liberoServing = false
    @State private var homeStartsLeft = true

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

            if isPad && mode == .scorekeeper {
                Section("Home roster") {
                    rosterEditor($homePlayers)
                }
                Section("Away roster") {
                    rosterEditor($awayPlayers)
                }
            } else {
                Section("Optional jerseys") {
                    Text("Courtside can score immediately. Add numbers if you want the server badge to show shirt numbers.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                    rosterEditor($homePlayers)
                    rosterEditor($awayPlayers)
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
                    .disabled(!codesAreValid)
            }
        }
        .onChange(of: beach) { _, isBeach in
            if isBeach {
                bestOfFive = false
            }
        }
    }

    private func rosterEditor(_ players: Binding<[Player]>) -> some View {
        ForEach(players.wrappedValue.indices, id: \.self) { index in
            HStack {
                TextField("#", value: players[index].jerseyNumber, format: .number)
                    .frame(width: 52)
                    .keyboardType(.numberPad)
                TextField("Name", text: players[index].displayName)
                Toggle("L", isOn: players[index].isLibero)
                    .labelsHidden()
                    .disabled(beach)
            }
        }
        .onDelete { offsets in
            players.wrappedValue.remove(atOffsets: offsets)
        }
    }

    private func start() {
        let preset = resolvedPreset()
        let config = MatchConfig(
            home: Team(name: homeName, code: homeCode, colorHex: "3B82F6", players: sanitized(homePlayers)),
            away: Team(name: awayName, code: awayCode, colorHex: "EF4444", players: sanitized(awayPlayers)),
            preset: preset,
            homeStartsOn: homeStartsLeft ? .left : .right
        )
        controller.startNewMatch(config: config)
        path.append(MatchRoute.live)
    }

    private var codesAreValid: Bool {
        Team.isValidCode(homeCode) && Team.isValidCode(awayCode)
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

    private func sanitized(_ players: [Player]) -> [Player] {
        var result = players
        let regulars = result.filter { !$0.isLibero }
        if regulars.count < 6 {
            var jersey = (result.map(\.jerseyNumber).max() ?? 0) + 1
            while result.filter({ !$0.isLibero }).count < 6 {
                result.append(Player(jerseyNumber: jersey, displayName: "Player \(jersey)"))
                jersey += 1
            }
        }
        return result
    }

    static func defaultRoster(start: Int) -> [Player] {
        var players = (0..<6).map { Player(jerseyNumber: start + $0, displayName: "") }
        players.append(Player(jerseyNumber: start + 10, displayName: "Libero", isLibero: true))
        players.append(Player(jerseyNumber: start + 11, displayName: "Libero 2", isLibero: true))
        players.append(Player(jerseyNumber: start + 6, displayName: "Sub"))
        players.append(Player(jerseyNumber: start + 7, displayName: "Sub 2"))
        return players
    }
}
