import Foundation

struct SeasonStats: Codable, Identifiable {
    let id: Int?
    let season: Int
    let playerId: Int?
    let pts: Double?
    let reb: Double?
    let ast: Double?
    let stl: Double?
    let blk: Double?
    let turnover: Double?
    let pf: Double?
    let fgPct: Double?
    let fg3Pct: Double?
    let ftPct: Double?
    let min: String?
    let gamesPlayed: Int?
    let player: PlayerRef?
    let team: Team?

    enum CodingKeys: String, CodingKey {
        case id
        case season
        case playerId = "player_id"
        case pts
        case reb
        case ast
        case stl
        case blk
        case turnover
        case pf
        case fgPct = "fg_pct"
        case fg3Pct = "fg3_pct"
        case ftPct = "ft_pct"
        case min
        case gamesPlayed = "games_played"
        case player
        case team
    }

    var ptsDisplay: String { formatStat(pts) }
    var rebDisplay: String { formatStat(reb) }
    var astDisplay: String { formatStat(ast) }
    var stlDisplay: String { formatStat(stl) }
    var blkDisplay: String { formatStat(blk) }

    private func formatStat(_ value: Double?) -> String {
        guard let v = value else { return "-" }
        return String(format: "%.1f", v)
    }
}

struct PlayerRef: Codable {
    let id: Int
    let firstName: String
    let lastName: String

    enum CodingKeys: String, CodingKey {
        case id
        case firstName = "first_name"
        case lastName = "last_name"
    }
}

struct SeasonStatsResponse: Codable {
    let data: [SeasonStats]
    let meta: PaginationMeta?
}

// MARK: - Team History
struct TeamHistory: Codable, Identifiable {
    var id: Int { teamId }
    let teamId: Int
    let team: Team
    let startSeason: Int
    let endSeason: Int?

    enum CodingKeys: String, CodingKey {
        case teamId = "team_id"
        case team
        case startSeason = "start_season"
        case endSeason = "end_season"
    }
}

struct TeamHistoryResponse: Codable {
    let data: [TeamHistory]
}
