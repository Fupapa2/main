import SwiftUI

@main
struct NBAEncyclopediaApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(FavoritesManager.shared)
        }
    }
}
