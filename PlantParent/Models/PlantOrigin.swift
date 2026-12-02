import Foundation

enum PlantOrigin: String, CaseIterable, Identifiable {
    case purchased
    case cutting
    case division

    var id: String { rawValue }

    var title: String {
        switch self {
        case .purchased: "Purchased"
        case .cutting: "Cutting"
        case .division: "Division"
        }
    }
}
