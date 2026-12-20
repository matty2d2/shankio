import SwiftUI
import SwiftData

@main
struct ShankioApp: App {
    var body: some Scene {
        WindowGroup {
            RootView()
                .shankioScreen()
        }
        .modelContainer(for: SavedMatch.self)
    }
}
