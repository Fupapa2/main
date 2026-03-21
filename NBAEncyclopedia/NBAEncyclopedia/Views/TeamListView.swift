import SwiftUI

struct TeamListView: View {
    @StateObject private var viewModel = TeamListViewModel()

    var body: some View {
        NavigationStack {
            Group {
                if viewModel.isLoading && !viewModel.hasTeams {
                    loadingView
                } else {
                    teamsList
                }
            }
            .navigationTitle("NBAチーム")
            .navigationBarTitleDisplayMode(.large)
            .task {
                await viewModel.loadTeams()
            }
            .refreshable {
                await viewModel.loadTeams()
            }
            .alert("エラー", isPresented: $viewModel.showError) {
                Button("再試行") {
                    Task { await viewModel.loadTeams() }
                }
                Button("閉じる", role: .cancel) {}
            } message: {
                Text(viewModel.errorMessage ?? "不明なエラーが発生しました")
            }
        }
    }

    private var loadingView: some View {
        VStack(spacing: 16) {
            ProgressView()
                .scaleEffect(1.5)
            Text("チームを読み込み中...")
                .foregroundStyle(.secondary)
        }
    }

    private var teamsList: some View {
        List {
            conferenceSectionView(
                conference: "Eastern Conference",
                teams: viewModel.eastTeams,
                icon: "⬇️"
            )

            conferenceSectionView(
                conference: "Western Conference",
                teams: viewModel.westTeams,
                icon: "⬆️"
            )
        }
        .listStyle(.insetGrouped)
    }

    private func conferenceSectionView(
        conference: String,
        teams: [Team],
        icon: String
    ) -> some View {
        Section {
            ForEach(teams) { team in
                NavigationLink(destination: PlayerListView(team: team)) {
                    TeamRowView(team: team)
                }
            }
        } header: {
            HStack {
                Text(conference)
                    .font(.headline)
                    .foregroundStyle(.primary)
                Spacer()
                Text("\(teams.count)チーム")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }
}

// MARK: - Team Row
struct TeamRowView: View {
    let team: Team

    var body: some View {
        HStack(spacing: 12) {
            // Team color badge
            ZStack {
                Circle()
                    .fill(team.primaryColor)
                    .frame(width: 44, height: 44)

                Text(team.abbreviation)
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(.white)
            }

            VStack(alignment: .leading, spacing: 4) {
                Text(team.fullName)
                    .font(.headline)
                    .foregroundStyle(.primary)

                HStack(spacing: 4) {
                    Image(systemName: "mappin.circle.fill")
                        .font(.caption2)
                        .foregroundStyle(team.primaryColor)
                    Text(team.city)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)

                    Text("•")
                        .foregroundStyle(.secondary)

                    Text(team.division)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            Spacer()
        }
        .padding(.vertical, 4)
    }
}

#Preview {
    TeamListView()
}
