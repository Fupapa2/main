import Foundation
import SwiftUI

struct Team: Codable, Identifiable, Hashable {
    let id: Int
    let abbreviation: String
    let city: String
    let conference: String
    let division: String
    let fullName: String
    let name: String

    enum CodingKeys: String, CodingKey {
        case id
        case abbreviation
        case city
        case conference
        case division
        case fullName = "full_name"
        case name
    }
}

// MARK: - Team Color Mapping
extension Team {
    var primaryColor: Color {
        TeamColors.primary(for: abbreviation)
    }

    var secondaryColor: Color {
        TeamColors.secondary(for: abbreviation)
    }
}

struct TeamColors {
    static func primary(for abbreviation: String) -> Color {
        switch abbreviation {
        case "ATL": return Color(red: 0.86, green: 0.08, blue: 0.24)
        case "BOS": return Color(red: 0.0, green: 0.5, blue: 0.31)
        case "BKN": return Color(red: 0.0, green: 0.0, blue: 0.0)
        case "CHA": return Color(red: 0.11, green: 0.22, blue: 0.38)
        case "CHI": return Color(red: 0.78, green: 0.04, blue: 0.15)
        case "CLE": return Color(red: 0.52, green: 0.05, blue: 0.12)
        case "DAL": return Color(red: 0.0, green: 0.39, blue: 0.7)
        case "DEN": return Color(red: 0.02, green: 0.22, blue: 0.45)
        case "DET": return Color(red: 0.78, green: 0.04, blue: 0.15)
        case "GSW": return Color(red: 0.09, green: 0.26, blue: 0.56)
        case "HOU": return Color(red: 0.78, green: 0.04, blue: 0.15)
        case "IND": return Color(red: 0.0, green: 0.27, blue: 0.56)
        case "LAC": return Color(red: 0.78, green: 0.04, blue: 0.15)
        case "LAL": return Color(red: 0.35, green: 0.18, blue: 0.58)
        case "MEM": return Color(red: 0.09, green: 0.22, blue: 0.43)
        case "MIA": return Color(red: 0.65, green: 0.04, blue: 0.18)
        case "MIL": return Color(red: 0.0, green: 0.29, blue: 0.18)
        case "MIN": return Color(red: 0.02, green: 0.22, blue: 0.45)
        case "NOP": return Color(red: 0.0, green: 0.22, blue: 0.38)
        case "NYK": return Color(red: 0.0, green: 0.39, blue: 0.7)
        case "OKC": return Color(red: 0.0, green: 0.46, blue: 0.74)
        case "ORL": return Color(red: 0.0, green: 0.46, blue: 0.74)
        case "PHI": return Color(red: 0.0, green: 0.39, blue: 0.7)
        case "PHX": return Color(red: 0.55, green: 0.1, blue: 0.55)
        case "POR": return Color(red: 0.78, green: 0.04, blue: 0.15)
        case "SAC": return Color(red: 0.36, green: 0.16, blue: 0.58)
        case "SAS": return Color(red: 0.2, green: 0.2, blue: 0.2)
        case "TOR": return Color(red: 0.78, green: 0.04, blue: 0.15)
        case "UTA": return Color(red: 0.0, green: 0.22, blue: 0.45)
        case "WAS": return Color(red: 0.0, green: 0.31, blue: 0.6)
        default: return Color.blue
        }
    }

    static func secondary(for abbreviation: String) -> Color {
        switch abbreviation {
        case "ATL": return Color(red: 0.8, green: 0.58, blue: 0.18)
        case "BOS": return Color(red: 0.8, green: 0.58, blue: 0.18)
        case "BKN": return Color(red: 1.0, green: 1.0, blue: 1.0)
        case "CHA": return Color(red: 0.42, green: 0.76, blue: 0.78)
        case "CHI": return Color(red: 0.0, green: 0.0, blue: 0.0)
        case "CLE": return Color(red: 0.85, green: 0.65, blue: 0.13)
        case "DAL": return Color(red: 0.78, green: 0.78, blue: 0.78)
        case "DEN": return Color(red: 1.0, green: 0.8, blue: 0.0)
        case "DET": return Color(red: 0.0, green: 0.39, blue: 0.7)
        case "GSW": return Color(red: 1.0, green: 0.73, blue: 0.07)
        case "HOU": return Color(red: 0.78, green: 0.78, blue: 0.78)
        case "IND": return Color(red: 1.0, green: 0.73, blue: 0.07)
        case "LAC": return Color(red: 0.0, green: 0.39, blue: 0.7)
        case "LAL": return Color(red: 1.0, green: 0.73, blue: 0.07)
        case "MEM": return Color(red: 0.56, green: 0.72, blue: 0.76)
        case "MIA": return Color(red: 0.85, green: 0.65, blue: 0.13)
        case "MIL": return Color(red: 0.8, green: 0.58, blue: 0.18)
        case "MIN": return Color(red: 0.14, green: 0.65, blue: 0.77)
        case "NOP": return Color(red: 0.85, green: 0.65, blue: 0.13)
        case "NYK": return Color(red: 1.0, green: 0.49, blue: 0.0)
        case "OKC": return Color(red: 0.0, green: 0.58, blue: 0.42)
        case "ORL": return Color(red: 0.0, green: 0.0, blue: 0.0)
        case "PHI": return Color(red: 0.78, green: 0.04, blue: 0.15)
        case "PHX": return Color(red: 1.0, green: 0.69, blue: 0.0)
        case "POR": return Color(red: 0.0, green: 0.0, blue: 0.0)
        case "SAC": return Color(red: 0.78, green: 0.78, blue: 0.78)
        case "SAS": return Color(red: 0.78, green: 0.78, blue: 0.78)
        case "TOR": return Color(red: 0.0, green: 0.0, blue: 0.0)
        case "UTA": return Color(red: 0.0, green: 0.6, blue: 0.56)
        case "WAS": return Color(red: 0.78, green: 0.04, blue: 0.15)
        default: return Color.gray
        }
    }
}
