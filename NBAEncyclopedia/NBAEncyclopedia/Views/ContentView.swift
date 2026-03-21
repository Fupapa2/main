import SwiftUI

struct ContentView: View {
    var body: some View {
        TabView {
            TeamListView()
                .tabItem {
                    Label("チーム", systemImage: "sportscourt.fill")
                }

            FavoritesView()
                .tabItem {
                    Label("お気に入り", systemImage: "star.fill")
                }
        }
        .tint(.orange)
    }
}

#Preview {
    ContentView()
}
