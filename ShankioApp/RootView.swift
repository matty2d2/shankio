import SwiftUI
import SwiftData
import UIKit

struct RootView: View {
    @Environment(\.modelContext) private var modelContext
    @State private var controller = MatchController()
    @AppStorage("shankio.iPadMode") private var storedMode = AppMode.scorekeeper.rawValue
    @State private var path = NavigationPath()

    private var isPad: Bool {
        UIDevice.current.userInterfaceIdiom == .pad
    }

    var body: some View {
        NavigationStack(path: $path) {
            MatchListView(controller: controller, isPad: isPad, storedMode: $storedMode, path: $path)
                .navigationDestination(for: MatchRoute.self) { route in
                    switch route {
                    case .setup:
                        MatchSetupView(controller: controller, isPad: isPad, mode: currentMode, path: $path)
                    case .live:
                        liveDestination
                            .id(controller.session?.config.id)
                    }
                }
        }
        .tint(ShankioTheme.amber)
        .onAppear {
            controller.attach(context: modelContext)
        }
    }

    private var currentMode: AppMode {
        isPad ? (AppMode(rawValue: storedMode) ?? .scorekeeper) : .courtside
    }

    @ViewBuilder
    private var liveDestination: some View {
        if isPad && currentMode == .scorekeeper {
            ScorekeeperMatchView(controller: controller)
        } else {
            CourtsideMatchView(controller: controller, isPad: isPad)
        }
    }
}

enum MatchRoute: Hashable {
    case setup
    case live
}
