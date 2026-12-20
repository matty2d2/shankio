import SwiftUI
import SwiftData

struct MatchListView: View {
    @Bindable var controller: MatchController
    var isPad: Bool
    @Binding var storedMode: String
    @Binding var path: NavigationPath
    @Query(sort: \SavedMatch.updatedAt, order: .reverse) private var matches: [SavedMatch]
    @Environment(\.modelContext) private var modelContext

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                header
                if isPad {
                    modePicker
                }
                Button {
                    path.append(MatchRoute.setup)
                } label: {
                    Label("New match", systemImage: "plus.circle.fill")
                        .font(.title3.weight(.semibold))
                        .frame(maxWidth: .infinity, minHeight: 56)
                }
                .buttonStyle(.borderedProminent)
                .tint(ShankioTheme.amber)

                Text("Saved matches")
                    .font(.headline)
                    .foregroundStyle(ShankioTheme.textSecondary)

                if matches.isEmpty {
                    Text("No matches yet. Start one courtside — everything stays on this device.")
                        .foregroundStyle(ShankioTheme.textSecondary)
                        .padding()
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(ShankioTheme.surface, in: RoundedRectangle(cornerRadius: 16))
                } else {
                    ForEach(matches) { match in
                        Button {
                            controller.load(match)
                            path.append(MatchRoute.live)
                        } label: {
                            matchRow(match)
                        }
                        .contextMenu {
                            Button("Delete", role: .destructive) {
                                modelContext.delete(match)
                            }
                        }
                    }
                }
            }
            .padding(20)
        }
        .shankioScreen()
        .navigationTitle("Shankio")
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Indoor volleyball scoring")
                .font(.largeTitle.bold())
            Text(isPad ? "iPad can run Scorekeeper or Courtside. iPhone is Courtside only." : "Courtside scoring with large tap targets. Works offline.")
                .foregroundStyle(ShankioTheme.textSecondary)
        }
    }

    private var modePicker: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("iPad mode")
                .font(.headline)
            Picker("Mode", selection: $storedMode) {
                ForEach(AppMode.allCases) { mode in
                    Text(mode.title).tag(mode.rawValue)
                }
            }
            .pickerStyle(.segmented)
            Text(AppMode(rawValue: storedMode)?.subtitle ?? "")
                .font(.subheadline)
                .foregroundStyle(ShankioTheme.textSecondary)
        }
        .padding()
        .background(ShankioTheme.surface, in: RoundedRectangle(cornerRadius: 16))
    }

    private func matchRow(_ match: SavedMatch) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text("\(match.homeName) vs \(match.awayName)")
                    .font(.headline)
                    .foregroundStyle(.white)
                Text(match.presetName)
                    .font(.subheadline)
                    .foregroundStyle(ShankioTheme.textSecondary)
            }
            Spacer()
            Text(match.isComplete ? "Final" : "Live")
                .font(.caption.weight(.bold))
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(match.isComplete ? ShankioTheme.success.opacity(0.2) : ShankioTheme.amber.opacity(0.2), in: Capsule())
                .foregroundStyle(match.isComplete ? ShankioTheme.success : ShankioTheme.amber)
        }
        .padding()
        .background(ShankioTheme.surface, in: RoundedRectangle(cornerRadius: 16))
    }
}
