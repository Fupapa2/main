import Foundation

struct Player: Codable, Identifiable, Hashable {
    let id: Int
    let firstName: String
    let lastName: String
    let position: String
    let height: String
    let weight: String
    let jerseyNumber: String?
    let college: String?
    let country: String?
    let draftYear: Int?
    let draftRound: Int?
    let draftNumber: Int?
    let team: Team?
    // Optional field for future wingspan data
    var wingspan: Double?

    enum CodingKeys: String, CodingKey {
        case id
        case firstName = "first_name"
        case lastName = "last_name"
        case position
        case height
        case weight
        case jerseyNumber = "jersey_number"
        case college
        case country
        case draftYear = "draft_year"
        case draftRound = "draft_round"
        case draftNumber = "draft_number"
        case team
        case wingspan
    }

    var fullName: String {
        "\(firstName) \(lastName)"
    }

    var heightInCm: String? {
        guard !height.isEmpty, height.contains("-") else { return nil }
        let parts = height.split(separator: "-")
        guard parts.count == 2,
              let feet = Double(parts[0]),
              let inches = Double(parts[1]) else { return nil }
        let totalInches = feet * 12 + inches
        let cm = totalInches * 2.54
        return String(format: "%.0f cm", cm)
    }

    var heightDisplay: String {
        guard !height.isEmpty else { return "N/A" }
        if let cm = heightInCm {
            return "\(height) ft (\(cm))"
        }
        return height
    }

    var weightDisplay: String {
        guard !weight.isEmpty else { return "N/A" }
        if let lbs = Double(weight) {
            let kg = lbs * 0.453592
            return "\(weight) lbs (\(String(format: "%.1f", kg)) kg)"
        }
        return weight
    }
}

// MARK: - API Response Wrappers
struct PlayersResponse: Codable {
    let data: [Player]
    let meta: PaginationMeta?
}

struct PlayerResponse: Codable {
    let data: Player
}

struct PaginationMeta: Codable {
    let totalPages: Int?
    let currentPage: Int?
    let nextPage: Int?
    let perPage: Int?
    let totalCount: Int?

    enum CodingKeys: String, CodingKey {
        case totalPages = "total_pages"
        case currentPage = "current_page"
        case nextPage = "next_page"
        case perPage = "per_page"
        case totalCount = "total_count"
    }
}
