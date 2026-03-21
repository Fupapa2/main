import Foundation
import SwiftUI
import Combine

@MainActor
final class PlayerListViewModel: ObservableObject {
    @Published var allPlayers: [Player] = []
    @Published var searchText = ""
    @Published var isLoading = false
    @Published var errorMessage: String?
    @Published var showError = false

    let team: Team
    private let apiService = NBAAPIService.shared

    init(team: Team) {
        self.team = team
    }

    var filteredPlayers: [Player] {
        if searchText.isEmpty {
            return allPlayers
        }
        return allPlayers.filter {
            $0.fullName.localizedCaseInsensitiveContains(searchText) ||
            $0.position.localizedCaseInsensitiveContains(searchText)
        }
    }

    func loadPlayers() async {
        guard !isLoading else { return }
        isLoading = true
        errorMessage = nil

        do {
            allPlayers = try await apiService.fetchAllPlayersForTeam(teamId: team.id)
        } catch {
            errorMessage = error.localizedDescription
            showError = true
        }

        isLoading = false
    }
}
