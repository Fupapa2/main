import SwiftUI

struct PlayerDetailView: View {
    @StateObject private var viewModel: PlayerDetailViewModel

    init(player: Player) {
        _viewModel = StateObject(wrappedValue: PlayerDetailViewModel(player: player))
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                // Header
                playerHeader

                if viewModel.isLoading {
                    ProgressView()
                        .frame(height: 200)
                } else {
                    // Profile Info
                    profileSection

                    // Draft Info
                    if viewModel.player.draftYear != nil {
                        draftSection
                    }

                    // Current Team
                    if let team = viewModel.player.team {
                        currentTeamSection(team: team)
                    }

                    // Team History
                    if !viewModel.teamHistory.isEmpty {
                        teamHistorySection
                    }

                    // Season Stats
                    if !viewModel.seasonStats.isEmpty {
                        seasonStatsSection
                    }
                }
            }
            .padding()
        }
        .navigationTitle(viewModel.player.fullName)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    viewModel.toggleFavorite()
                } label: {
                    Image(systemName: viewModel.isFavorite ? "star.fill" : "star")
                        .foregroundStyle(viewModel.isFavorite ? .yellow : .gray)
                        .imageScale(.large)
                }
            }
        }
        .task {
            await viewModel.loadDetails()
        }
        .alert("エラー", isPresented: $viewModel.showError) {
            Button("再試行") {
                Task { await viewModel.loadDetails() }
            }
            Button("閉じる", role: .cancel) {}
        } message: {
            Text(viewModel.errorMessage ?? "不明なエラーが発生しました")
        }
    }

    // MARK: - Header
    private var playerHeader: some View {
        let teamColor = viewModel.player.team?.primaryColor ?? .blue

        return ZStack {
            RoundedRectangle(cornerRadius: 20)
                .fill(
                    LinearGradient(
                        colors: [teamColor, teamColor.opacity(0.6)],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )

            VStack(spacing: 12) {
                // Avatar
                ZStack {
                    Circle()
                        .fill(.white.opacity(0.2))
                        .frame(width: 80, height: 80)

                    if let jersey = viewModel.player.jerseyNumber {
                        VStack(spacing: 0) {
                            Text("#")
                                .font(.system(size: 14, weight: .bold))
                            Text(jersey)
                                .font(.system(size: 32, weight: .heavy, design: .rounded))
                        }
                        .foregroundStyle(.white)
                    } else {
                        Image(systemName: "person.fill")
                            .font(.system(size: 40))
                            .foregroundStyle(.white.opacity(0.8))
                    }
                }

                Text(viewModel.player.fullName)
                    .font(.title2)
                    .fontWeight(.bold)
                    .foregroundStyle(.white)

                if !viewModel.player.position.isEmpty {
                    Text(viewModel.player.position)
                        .font(.subheadline)
                        .foregroundStyle(.white.opacity(0.85))
                        .padding(.horizontal, 12)
                        .padding(.vertical, 4)
                        .background(Capsule().fill(.white.opacity(0.2)))
                }
            }
            .padding(.vertical, 24)
        }
    }

    // MARK: - Profile Section
    private var profileSection: some View {
        let teamColor = viewModel.player.team?.primaryColor ?? .blue

        return DetailCardView(title: "プロフィール", icon: "person.text.rectangle", color: teamColor) {
            VStack(spacing: 0) {
                DetailRowView(label: "身長", value: viewModel.player.heightDisplay, color: teamColor)
                Divider().padding(.horizontal)
                DetailRowView(label: "体重", value: viewModel.player.weightDisplay, color: teamColor)
                if let college = viewModel.player.college, !college.isEmpty {
                    Divider().padding(.horizontal)
                    DetailRowView(label: "出身校", value: college, color: teamColor)
                }
                if let country = viewModel.player.country, !country.isEmpty {
                    Divider().padding(.horizontal)
                    DetailRowView(label: "国籍", value: country, color: teamColor)
                }
            }
        }
    }

    // MARK: - Draft Section
    private var draftSection: some View {
        let teamColor = viewModel.player.team?.primaryColor ?? .blue
        let player = viewModel.player

        return DetailCardView(title: "ドラフト情報", icon: "trophy.fill", color: teamColor) {
            VStack(spacing: 0) {
                if let year = player.draftYear {
                    DetailRowView(label: "ドラフト年", value: "\(year)年", color: teamColor)
                    Divider().padding(.horizontal)
                }
                if let round = player.draftRound {
                    DetailRowView(label: "ラウンド", value: "第\(round)巡", color: teamColor)
                    Divider().padding(.horizontal)
                }
                if let pick = player.draftNumber {
                    DetailRowView(label: "指名順位", value: pick.ordinal + " pick", color: teamColor)
                }
            }
        }
    }

    // MARK: - Current Team Section
    private func currentTeamSection(_ team: Team) -> some View {
        DetailCardView(title: "現所属チーム", icon: "building.2.fill", color: team.primaryColor) {
            HStack(spacing: 12) {
                ZStack {
                    Circle()
                        .fill(team.primaryColor)
                        .frame(width: 40, height: 40)
                    Text(team.abbreviation)
                        .font(.system(size: 11, weight: .bold))
                        .foregroundStyle(.white)
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text(team.fullName)
                        .font(.headline)
                    Text("\(team.city) • \(team.conference) • \(team.division)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Spacer()
            }
            .padding()
        }
    }

    // MARK: - Team History Section
    private var teamHistorySection: some View {
        let teamColor = viewModel.player.team?.primaryColor ?? .blue

        return DetailCardView(title: "チーム遍歴", icon: "clock.arrow.circlepath", color: teamColor) {
            VStack(spacing: 0) {
                ForEach(Array(viewModel.teamHistory.enumerated()), id: \.element.id) { index, history in
                    HStack(spacing: 12) {
                        ZStack {
                            Circle()
                                .fill(history.team.primaryColor.opacity(0.2))
                                .frame(width: 36, height: 36)
                            Text(history.team.abbreviation)
                                .font(.system(size: 9, weight: .bold))
                                .foregroundStyle(history.team.primaryColor)
                        }

                        VStack(alignment: .leading, spacing: 2) {
                            Text(history.team.fullName)
                                .font(.subheadline)
                                .fontWeight(.medium)

                            HStack {
                                Text("\(history.startSeason)")
                                if let end = history.endSeason {
                                    Text("→")
                                    Text("\(end)")
                                } else {
                                    Text("→ 現在")
                                }
                            }
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        }

                        Spacer()
                    }
                    .padding()

                    if index < viewModel.teamHistory.count - 1 {
                        Divider().padding(.horizontal)
                    }
                }
            }
        }
    }

    // MARK: - Season Stats Section
    private var seasonStatsSection: some View {
        let teamColor = viewModel.player.team?.primaryColor ?? .blue

        return DetailCardView(title: "シーズン成績", icon: "chart.bar.fill", color: teamColor) {
            VStack(spacing: 0) {
                // Header row
                HStack {
                    Text("シーズン")
                        .frame(width: 70, alignment: .leading)
                    Spacer()
                    Text("得点")
                        .frame(width: 40)
                    Text("REB")
                        .frame(width: 40)
                    Text("AST")
                        .frame(width: 40)
                    Text("STL")
                        .frame(width: 40)
                    Text("BLK")
                        .frame(width: 40)
                }
                .font(.caption)
                .fontWeight(.bold)
                .foregroundStyle(.secondary)
                .padding()

                Divider()

                ForEach(Array(viewModel.seasonStats.enumerated()), id: \.element.id ?? \.offset) { index, stats in
                    HStack {
                        Text("\(stats.season)-\((stats.season + 1) % 100)")
                            .font(.subheadline)
                            .fontWeight(.medium)
                            .frame(width: 70, alignment: .leading)

                        Spacer()

                        StatValueView(value: stats.ptsDisplay, label: "得点", color: teamColor)
                            .frame(width: 40)
                        StatValueView(value: stats.rebDisplay, label: "REB", color: .gray)
                            .frame(width: 40)
                        StatValueView(value: stats.astDisplay, label: "AST", color: .gray)
                            .frame(width: 40)
                        StatValueView(value: stats.stlDisplay, label: "STL", color: .gray)
                            .frame(width: 40)
                        StatValueView(value: stats.blkDisplay, label: "BLK", color: .gray)
                            .frame(width: 40)
                    }
                    .padding(.horizontal)
                    .padding(.vertical, 10)

                    if index < viewModel.seasonStats.count - 1 {
                        Divider().padding(.horizontal)
                    }
                }
            }
        }
    }
}

// MARK: - Reusable Components

struct DetailCardView<Content: View>: View {
    let title: String
    let icon: String
    let color: Color
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 8) {
                Image(systemName: icon)
                    .foregroundStyle(color)
                Text(title)
                    .font(.headline)
            }
            .padding()

            Divider()

            content
        }
        .background(
            RoundedRectangle(cornerRadius: Constants.UI.cornerRadius)
                .fill(Color(.systemBackground))
                .shadow(color: .black.opacity(0.08), radius: 8, x: 0, y: 2)
        )
    }
}

struct DetailRowView: View {
    let label: String
    let value: String
    let color: Color

    var body: some View {
        HStack {
            Text(label)
                .font(.subheadline)
                .foregroundStyle(.secondary)
            Spacer()
            Text(value)
                .font(.subheadline)
                .fontWeight(.medium)
                .foregroundStyle(.primary)
        }
        .padding()
    }
}

struct StatValueView: View {
    let value: String
    let label: String
    let color: Color

    var body: some View {
        Text(value)
            .font(.subheadline)
            .fontWeight(value == "-" ? .regular : .semibold)
            .foregroundStyle(value == "-" ? Color.secondary : color)
            .monospacedDigit()
    }
}

#Preview {
    NavigationStack {
        PlayerDetailView(player: Player(
            id: 1,
            firstName: "LeBron",
            lastName: "James",
            position: "F",
            height: "6-9",
            weight: "250",
            jerseyNumber: "23",
            college: "St. Vincent-St. Mary",
            country: "USA",
            draftYear: 2003,
            draftRound: 1,
            draftNumber: 1,
            team: nil,
            wingspan: nil
        ))
    }
}
