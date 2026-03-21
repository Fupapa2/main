import SwiftUI

struct FavoritesView: View {
    @StateObject private var viewModel = FavoritesViewModel()
    @StateObject private var favoritesManager = FavoritesManager.shared

    var body: some View {
        NavigationStack {
            Group {
                if viewModel.isLoading {
                    loadingView
                } else if viewModel.favoritePlayers.isEmpty {
                    emptyView
                } else {
                    playersList
                }
            }
            .navigationTitle("お気に入り")
            .navigationBarTitleDisplayMode(.large)
            .task {
                await viewModel.loadFavorites()
            }
            .onChange(of: favoritesManager.favoriteIds) { _, _ in
                Task { await viewModel.loadFavorites() }
            }
        }
    }

    private var loadingView: some View {
        VStack(spacing: 16) {
            ProgressView()
                .scaleEffect(1.5)
            Text("お気に入りを読み込み中...")
                .foregroundStyle(.secondary)
        }
    }

    private var emptyView: some View {
        ContentUnavailableView {
            Label("お気に入りなし", systemImage: "star.slash")
        } description: {
            Text("選手詳細画面の★ボタンでお気に入りに追加できます")
        }
    }

    private var playersList: some View {
        List {
            ForEach(viewModel.favoritePlayers) { player in
                NavigationLink(destination: PlayerDetailView(player: player)) {
                    FavoritePlayerRowView(player: player)
                }
                .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                    Button(role: .destructive) {
                        withAnimation {
                            favoritesManager.removeFavorite(playerId: player.id)
                        }
                    } label: {
                        Label("削除", systemImage: "star.slash")
                    }
                }
            }
        }
        .listStyle(.plain)
    }
}

// MARK: - Favorite Player Row
struct FavoritePlayerRowView: View {
    let player: Player

    var body: some View {
        HStack(spacing: 12) {
            let teamColor = player.team?.primaryColor ?? .blue

            ZStack {
                Circle()
                    .fill(
                        LinearGradient(
                            colors: [teamColor, teamColor.opacity(0.7)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 48, height: 48)

                VStack(spacing: 0) {
                    if let jersey = player.jerseyNumber {
                        Text("#\(jersey)")
                            .font(.system(size: 13, weight: .bold))
                    } else {
                        Image(systemName: "person.fill")
                            .font(.system(size: 18))
                    }
                }
                .foregroundStyle(.white)
            }

            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(player.fullName)
                        .font(.headline)
                    Image(systemName: "star.fill")
                        .font(.caption)
                        .foregroundStyle(.yellow)
                }

                HStack(spacing: 8) {
                    if let team = player.team {
                        Text(team.abbreviation)
                            .font(.caption)
                            .fontWeight(.semibold)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Capsule().fill(teamColor.opacity(0.15)))
                            .foregroundStyle(teamColor)
                    }

                    if !player.position.isEmpty {
                        Text(player.position)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }

                    if !player.height.isEmpty {
                        Text(player.height)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }

            Spacer()
        }
        .padding(.vertical, 4)
    }
}

#Preview {
    FavoritesView()
}
