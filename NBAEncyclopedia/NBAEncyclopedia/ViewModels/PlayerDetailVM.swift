import Foundation
import SwiftUI

@MainActor
final class PlayerDetailViewModel: ObservableObject {
    @Published var player: Player
    @Published var seasonStats: [SeasonStats] = []
    @Published var teamHistory: [TeamHistory] = []
    @Published var isLoading = false
    @Published var errorMessage: String?
    @Published var showError = false
    @Published var isFavorite = false

    private let apiService = NBAAPIService.shared
    private let favoritesManager = FavoritesManager.shared

    init(player: Player) {
        self.player = player
        self.isFavorite = favoritesManager.isFavorite(playerId: player.id)
    }

    func loadDetails() async {
        guard !isLoading else { return }
        isLoading = true
        errorMessage = nil

        async let statsTask = fetchSeasonStats()
        async let historyTask = fetchTeamHistory()
        async let playerTask = refreshPlayer()

        await statsTask
        await historyTask
        await playerTask

        isLoading = false
    }

    private func fetchSeasonStats() async {
        do {
            seasonStats = try await apiService.fetchSeasonStats(playerId: player.id)
        } catch {
            // Stats failure is non-critical, don't show error for this
        }
    }

    private func fetchTeamHistory() async {
        do {
            teamHistory = try await apiService.fetchPlayerTeamHistory(playerId: player.id)
        } catch {
            // Team history failure is non-critical
        }
    }

    private func refreshPlayer() async {
        do {
            player = try await apiService.fetchPlayer(id: player.id)
        } catch {
            errorMessage = error.localizedDescription
            showError = true
        }
    }

    func toggleFavorite() {
        if isFavorite {
            favoritesManager.removeFavorite(playerId: player.id)
        } else {
            favoritesManager.addFavorite(playerId: player.id)
        }
        isFavorite.toggle()
    }
}

// MARK: - Favorites Manager
final class FavoritesManager: ObservableObject {
    static let shared = FavoritesManager()

    @Published var favoriteIds: Set<Int> = []

    private let key = Constants.UserDefaults.favoritesKey

    private init() {
        load()
    }

    func isFavorite(playerId: Int) -> Bool {
        favoriteIds.contains(playerId)
    }

    func addFavorite(playerId: Int) {
        favoriteIds.insert(playerId)
        save()
    }

    func removeFavorite(playerId: Int) {
        favoriteIds.remove(playerId)
        save()
    }

    func toggleFavorite(playerId: Int) {
        if isFavorite(playerId: playerId) {
            removeFavorite(playerId: playerId)
        } else {
            addFavorite(playerId: playerId)
        }
    }

    private func load() {
        let stored = UserDefaults.standard.array(forKey: key) as? [Int] ?? []
        favoriteIds = Set(stored)
    }

    private func save() {
        UserDefaults.standard.set(Array(favoriteIds), forKey: key)
    }
}

// MARK: - Favorites List ViewModel
@MainActor
final class FavoritesViewModel: ObservableObject {
    @Published var favoritePlayers: [Player] = []
    @Published var isLoading = false
    @Published var errorMessage: String?
    @Published var showError = false

    private let apiService = NBAAPIService.shared
    let favoritesManager = FavoritesManager.shared

    func loadFavorites() async {
        let ids = Array(favoritesManager.favoriteIds)
        guard !ids.isEmpty else {
            favoritePlayers = []
            return
        }

        isLoading = true
        var players: [Player] = []

        await withTaskGroup(of: Player?.self) { group in
            for id in ids {
                group.addTask {
                    try? await self.apiService.fetchPlayer(id: id)
                }
            }
            for await player in group {
                if let p = player {
                    players.append(p)
                }
            }
        }

        favoritePlayers = players.sorted { $0.lastName < $1.lastName }
        isLoading = false
    }
}
