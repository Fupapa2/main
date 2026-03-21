import Foundation

enum APIError: LocalizedError {
    case invalidURL
    case requestFailed(statusCode: Int)
    case decodingFailed(Error)
    case noAPIKey
    case networkUnavailable
    case unknown(Error)

    var errorDescription: String? {
        switch self {
        case .invalidURL:
            return "Invalid URL"
        case .requestFailed(let code):
            return "Request failed with status code \(code)"
        case .decodingFailed(let error):
            return "Failed to decode response: \(error.localizedDescription)"
        case .noAPIKey:
            return "API key not found. Please set NBA_API_KEY in Info.plist"
        case .networkUnavailable:
            return "Network is unavailable. Please check your connection."
        case .unknown(let error):
            return error.localizedDescription
        }
    }
}

actor NBAAPIService {
    static let shared = NBAAPIService()

    private let baseURL = "https://api.balldontlie.io/v1"
    private var apiKey: String {
        get throws {
            guard let key = Bundle.main.infoDictionary?["NBA_API_KEY"] as? String,
                  !key.isEmpty,
                  key != "YOUR_API_KEY_HERE" else {
                throw APIError.noAPIKey
            }
            return key
        }
    }

    private var session: URLSession {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 30
        config.timeoutIntervalForResource = 60
        return URLSession(configuration: config)
    }

    // MARK: - Generic Request
    private func request<T: Decodable>(_ endpoint: String, queryItems: [URLQueryItem] = []) async throws -> T {
        let key = try apiKey

        guard var components = URLComponents(string: "\(baseURL)\(endpoint)") else {
            throw APIError.invalidURL
        }

        if !queryItems.isEmpty {
            components.queryItems = queryItems
        }

        guard let url = components.url else {
            throw APIError.invalidURL
        }

        var urlRequest = URLRequest(url: url)
        urlRequest.httpMethod = "GET"
        urlRequest.setValue(key, forHTTPHeaderField: "Authorization")
        urlRequest.setValue("application/json", forHTTPHeaderField: "Accept")

        do {
            let (data, response) = try await session.data(for: urlRequest)

            guard let httpResponse = response as? HTTPURLResponse else {
                throw APIError.unknown(URLError(.badServerResponse))
            }

            guard (200...299).contains(httpResponse.statusCode) else {
                throw APIError.requestFailed(statusCode: httpResponse.statusCode)
            }

            let decoder = JSONDecoder()
            do {
                return try decoder.decode(T.self, from: data)
            } catch {
                throw APIError.decodingFailed(error)
            }
        } catch let error as APIError {
            throw error
        } catch let error as URLError {
            if error.code == .notConnectedToInternet || error.code == .networkConnectionLost {
                throw APIError.networkUnavailable
            }
            throw APIError.unknown(error)
        } catch {
            throw APIError.unknown(error)
        }
    }

    // MARK: - Teams
    func fetchAllTeams() async throws -> [Team] {
        let response: TeamsResponse = try await request("/teams")
        return response.data.sorted { $0.fullName < $1.fullName }
    }

    // MARK: - Players
    func fetchPlayers(teamId: Int, page: Int = 1, perPage: Int = 100) async throws -> PlayersResponse {
        let queryItems = [
            URLQueryItem(name: "team_ids[]", value: "\(teamId)"),
            URLQueryItem(name: "page", value: "\(page)"),
            URLQueryItem(name: "per_page", value: "\(perPage)")
        ]
        return try await request("/players", queryItems: queryItems)
    }

    func fetchAllPlayersForTeam(teamId: Int) async throws -> [Player] {
        var allPlayers: [Player] = []
        var currentPage = 1
        var hasMore = true

        while hasMore {
            let response = try await fetchPlayers(teamId: teamId, page: currentPage)
            allPlayers.append(contentsOf: response.data)

            if let meta = response.meta,
               let nextPage = meta.nextPage {
                currentPage = nextPage
            } else {
                hasMore = false
            }
        }

        return allPlayers.sorted { $0.lastName < $1.lastName }
    }

    func fetchPlayer(id: Int) async throws -> Player {
        let response: PlayerResponse = try await request("/players/\(id)")
        return response.data
    }

    // MARK: - Season Stats
    func fetchSeasonStats(playerId: Int) async throws -> [SeasonStats] {
        let queryItems = [
            URLQueryItem(name: "player_ids[]", value: "\(playerId)"),
            URLQueryItem(name: "per_page", value: "100")
        ]
        let response: SeasonStatsResponse = try await request("/season_averages", queryItems: queryItems)
        return response.data.sorted { $0.season > $1.season }
    }

    // MARK: - Team History (Player's past teams)
    func fetchPlayerTeamHistory(playerId: Int) async throws -> [TeamHistory] {
        let queryItems = [
            URLQueryItem(name: "player_id", value: "\(playerId)")
        ]
        let response: TeamHistoryResponse = try await request("/player_team_history", queryItems: queryItems)
        return response.data.sorted { $0.startSeason > $1.startSeason }
    }
}

// MARK: - Teams Response
private struct TeamsResponse: Codable {
    let data: [Team]
}
