import SwiftUI
import SwiftData
import UIKit

struct RootView: View {
    @Environment(\.modelContext) private var modelContext
    @State private var controller = MatchController()
    @State private var path = NavigationPath()

    private var isPad: Bool {
        UIDevice.current.userInterfaceIdiom == .pad
    }

    var body: some View {
        NavigationStack(path: $path) {
            MatchListView(controller: controller, isPad: isPad, path: $path)
                .navigationDestination(for: MatchRoute.self) { route in
                    switch route {
                    case .setup:
                        MatchSetupView(controller: controller, path: $path)
                    case .live:
                        ScorekeeperMatchView(controller: controller)
                            .id(controller.session?.config.id)
                    }
                }
        }
        .tint(ShankioTheme.amber)
        .onAppear {
            controller.attach(context: modelContext)
        }
    }
}

enum MatchRoute: Hashable {
    case setup
    case live
}
