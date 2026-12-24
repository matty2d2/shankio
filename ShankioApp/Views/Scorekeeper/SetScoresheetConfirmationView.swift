import PDFKit
import SwiftUI
import ShankioCore

struct SetScoresheetConfirmationView: View {
    @Bindable var controller: MatchController
    var onConfirm: () -> Void

    @State private var setImage: UIImage?

    var body: some View {
        VStack(spacing: 12) {
            resultHeader
            Text("Check the written set on the scoresheet. Undo the last action if something is wrong, or confirm to change sides.")
                .font(.subheadline)
                .foregroundStyle(ShankioTheme.textSecondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal)

            Group {
                if let setImage {
                    Image(uiImage: setImage)
                        .resizable()
                        .scaledToFit()
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .padding(8)
                } else {
                    ProgressView("Preparing scoresheet")
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
            .background(Color.white, in: RoundedRectangle(cornerRadius: 12))
            .padding(.horizontal)

            HStack(spacing: 12) {
                Button("Undo last action") {
                    controller.requestUndo()
                }
                .buttonStyle(.bordered)
                .frame(maxWidth: .infinity, minHeight: 52)

                Button(confirmTitle, action: onConfirm)
                    .buttonStyle(.borderedProminent)
                    .tint(ShankioTheme.amber)
                    .frame(maxWidth: .infinity, minHeight: 52)
            }
            .padding(.horizontal)
            .padding(.bottom, 8)
        }
        .padding(.top, 8)
        .undoTimingConfirmation(controller)
        .onAppear(perform: refreshPreview)
        .onChange(of: controller.session?.events.count) { _, _ in
            refreshPreview()
        }
    }

    private var resultHeader: some View {
        VStack(spacing: 4) {
            Text(title)
                .font(.title2.bold())
            if let set = controller.state?.currentSet, let config = controller.config {
                Text("\(config.home.name)  \(set.scoreHome) – \(set.scoreAway)  \(config.away.name)")
                    .font(.title3.weight(.semibold))
                if let winner = set.winner {
                    Text("\(config.team(winner).name) wins the set")
                        .font(.subheadline)
                        .foregroundStyle(ShankioTheme.textSecondary)
                }
            }
        }
        .padding(.horizontal)
    }

    private var title: String {
        if controller.state?.phase == .complete {
            return "Match complete"
        }
        let setIndex = controller.state?.currentSet?.index ?? max((controller.state?.nextSetIndex ?? 2) - 1, 1)
        return "Set \(setIndex) complete"
    }

    private var confirmTitle: String {
        controller.state?.phase == .complete ? "Confirm scoresheet" : "Confirm change sides"
    }

    private func refreshPreview() {
        guard let session = controller.session, let setIndex = session.state.currentSet?.index else {
            setImage = nil
            return
        }
        setImage = PDFExporter.confirmationSetImage(
            config: session.config,
            events: session.events,
            setIndex: setIndex
        )
    }
}
