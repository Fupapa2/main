import Foundation
import SwiftUI

@MainActor
final class TeamListViewModel: ObservableObject {
    @Published var eastTeams: [Team] = []
    @Published var westTeams: [Team] = []
    @Published var isLoading = false
    @Published var errorMessage: String?
    @Published var showError = false

    private let apiService = NBAAPIService.shared

    var hasTeams: Bool {
        !eastTeams.isEmpty || !westTeams.isEmpty
    }

    func loadTeams() async {
        guard !isLoading else { return }
        isLoading = true
        errorMessage = nil

        do {
            let teams = try await apiService.fetchAllTeams()
            let east = teams.filter { $0.conference.lowercased() == "east" }
            let west = teams.filter { $0.conference.lowercased() == "west" }
            self.eastTeams = east
            self.westTeams = west
        } catch {
            errorMessage = error.localizedDescription
            showError = true
        }

        isLoading = false
    }
}
