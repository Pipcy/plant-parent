import Foundation
import SwiftData

@Model
final class PlantContainer {
    var name: String = ""
    var createdAt: Date

    @Relationship(deleteRule: .nullify, inverse: \Plant.container)
    var plants: [Plant] = []

    init(name: String = "", createdAt: Date = .now) {
        self.name = name
        self.createdAt = createdAt
    }

    var activePlants: [Plant] {
        plants
            .filter(\.isActive)
            .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    var sharesCare: Bool {
        activePlants.count > 1
    }

    var displayName: String {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty {
            return trimmed
        }

        let names = activePlants.map(\.name)
        switch names.count {
        case 0:
            return "Empty pot"
        case 1:
            return names[0]
        case 2:
            return "\(names[0]) & \(names[1])"
        default:
            return "\(names[0]) & \(names.count - 1) others"
        }
    }
}
