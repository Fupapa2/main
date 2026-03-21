import SwiftUI

struct PlayerListView: View {
    @StateObject private var viewModel: PlayerListViewModel

    init(team: Team) {
        _viewModel = StateObject(wrappedValue: PlayerListViewModel(team: team))
    }

    var body: some View {
        Group {
            if viewModel.isLoading && viewModel.allPlayers.isEmpty {
                loadingView
            } else if viewModel.allPlayers.isEmpty {
                emptyView
            } else {
                playersList
            }
        }
        .navigationTitle(viewModel.team.name)
        .navigationBarTitleDisplayMode(.large)
        .searchable(
            text: $viewModel.searchText,
            placement: .navigationBarDrawer(displayMode: .always),
            prompt: "選手を検索"
        )
        .task {
            await viewModel.loadPlayers()
        }
        .refreshable {
            await viewModel.loadPlayers()
        }
        .alert("エラー", isPresented: $viewModel.showError) {
            Button("再試行") {
                Task { await viewModel.loadPlayers() }
            }
            Button("閉じる", role: .cancel) {}
        } message: {
            Text(viewModel.errorMessage ?? "不明なエラーが発生しました")
        }
    }

    private var loadingView: some View {
        VStack(spacing: 16) {
            ProgressView()
                .scaleEffect(1.5)
            Text("ロスターを読み込み中...")
                .foregroundStyle(.secondary)
        }
    }

    private var emptyView: some View {
        ContentUnavailableView(
            "選手が見つかりません",
            systemImage: "person.slash",
            description: Text(viewModel.searchText.isEmpty
                ? "このチームの選手情報がありません"
                : "「\(viewModel.searchText)」に一致する選手はいません")
        )
    }

    private var playersList: some View {
        List(viewModel.filteredPlayers) { player in
            NavigationLink(destination: PlayerDetailView(player: player)) {
                PlayerRowView(player: player, teamColor: viewModel.team.primaryColor)
            }
        }
        .listStyle(.plain)
        .overlay(alignment: .top) {
            if !viewModel.allPlayers.isEmpty {
                Text("\(viewModel.filteredPlayers.count)人の選手")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .padding(.vertical, 4)
                    .frame(maxWidth: .infinity)
                    .background(.ultraThinMaterial)
            }
        }
    }
}

// MARK: - Player Row
struct PlayerRowView: View {
    let player: Player
    let teamColor: Color
    @StateObject private var favorites = FavoritesManager.shared

    var body: some View {
        HStack(spacing: 12) {
            // Jersey number badge
            ZStack {
                RoundedRectangle(cornerRadius: 8)
                    .fill(teamColor.opacity(0.15))
                    .frame(width: 44, height: 44)
                    .overlay(
                        RoundedRectangle(cornerRadius: 8)
                            .strokeBorder(teamColor.opacity(0.3), lineWidth: 1)
                    )

                if let jersey = player.jerseyNumber {
                    Text("#\(jersey)")
                        .font(.system(size: 13, weight: .bold, design: .monospaced))
                        .foregroundStyle(teamColor)
                } else {
                    Image(systemName: "person.fill")
                        .foregroundStyle(teamColor)
                }
            }

            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(player.fullName)
                        .font(.headline)

                    if favorites.isFavorite(playerId: player.id) {
                        Image(systemName: "star.fill")
                            .font(.caption)
                            .foregroundStyle(.yellow)
                    }
                }

                HStack(spacing: 8) {
                    if !player.position.isEmpty {
                        PositionBadge(position: player.position, color: teamColor)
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

// MARK: - Position Badge
struct PositionBadge: View {
    let position: String
    let color: Color

    var body: some View {
        Text(position)
            .font(.caption2)
            .fontWeight(.semibold)
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(
                Capsule()
                    .fill(color.opacity(0.15))
            )
            .foregroundStyle(color)
    }
}

#Preview {
    NavigationStack {
        PlayerListView(team: Team(
            id: 1,
            abbreviation: "LAL",
            city: "Los Angeles",
            conference: "West",
            division: "Pacific",
            fullName: "Los Angeles Lakers",
            name: "Lakers"
        ))
    }
}
