import SwiftUI
import SwiftData

struct MatchListView: View {
    @Bindable var controller: MatchController
    var isPad: Bool
    @Binding var storedMode: String
    @Binding var path: NavigationPath
    @Query(sort: \SavedMatch.updatedAt, order: .reverse) private var matches: [SavedMatch]
    @Environment(\.modelContext) private var modelContext
    @State private var pendingDelete: SavedMatch?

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

                if let banner = controller.banner, controller.session == nil {
                    Text(banner)
                        .foregroundStyle(ShankioTheme.danger)
                }

                if matches.isEmpty {
                    Text("No matches yet. Start one courtside — everything stays on this device.")
                        .foregroundStyle(ShankioTheme.textSecondary)
                        .padding()
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(ShankioTheme.surface, in: RoundedRectangle(cornerRadius: 16))
                } else {
                    ForEach(matches) { match in
                        SavedMatchRow(
                            match: match,
                            showsVisibleDelete: isPad || DeviceKind.isLaptop,
                            onOpen: {
                                controller.load(match)
                                if controller.session != nil {
                                    path.append(MatchRoute.live)
                                }
                            },
                            onDelete: { pendingDelete = match }
                        )
                    }
                }
            }
            .padding(20)
        }
        .shankioScreen()
        .navigationTitle("Shankio")
        .confirmationDialog(
            "Delete this match?",
            isPresented: Binding(
                get: { pendingDelete != nil },
                set: { if !$0 { pendingDelete = nil } }
            ),
            titleVisibility: .visible
        ) {
            Button("Delete", role: .destructive) {
                if let pendingDelete {
                    delete(pendingDelete)
                }
                pendingDelete = nil
            }
            Button("Cancel", role: .cancel) {
                pendingDelete = nil
            }
        } message: {
            if let pendingDelete {
                Text("\(pendingDelete.homeName) vs \(pendingDelete.awayName)")
            }
        }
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

    private func delete(_ match: SavedMatch) {
        controller.forgetIfLoaded(match)
        modelContext.delete(match)
        try? modelContext.save()
    }
}

private struct SavedMatchRow: View {
    let match: SavedMatch
    var showsVisibleDelete: Bool
    var onOpen: () -> Void
    var onDelete: () -> Void

    @State private var offset: CGFloat = 0
    @State private var dragStart: CGFloat = 0
    private let actionWidth: CGFloat = 64

    var body: some View {
        if showsVisibleDelete {
            HStack(spacing: 8) {
                openButton
                deleteButton
            }
        } else {
            ZStack(alignment: .trailing) {
                swipeDeleteButton
                openButton
                    .offset(x: offset)
                    .gesture(swipeGesture)
            }
            .clipped()
        }
    }

    private var openButton: some View {
        Button(action: onOpen) {
            matchSummary
        }
        .buttonStyle(.borderless)
        .contentShape(Rectangle())
    }

    private var deleteButton: some View {
        Button(action: onDelete) {
            Image(systemName: "trash")
                .font(.body.weight(.semibold))
                .foregroundStyle(.white)
                .frame(width: 44, height: 44)
                .background(Color.red)
                .clipShape(RoundedRectangle(cornerRadius: 2, style: .continuous))
        }
        .buttonStyle(.borderless)
        .accessibilityLabel("Delete \(match.homeName) vs \(match.awayName)")
    }

    private var swipeDeleteButton: some View {
        Button(action: onDelete) {
            Image(systemName: "trash")
                .font(.body.weight(.semibold))
                .foregroundStyle(.white)
                .frame(width: actionWidth)
                .frame(maxHeight: .infinity)
                .background(Color.red)
                .clipShape(RoundedRectangle(cornerRadius: 2, style: .continuous))
        }
        .buttonStyle(.borderless)
        .opacity(offset < 0 ? 1 : 0)
    }

    private var matchSummary: some View {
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
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
        .background(ShankioTheme.surface, in: RoundedRectangle(cornerRadius: 16))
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
}
