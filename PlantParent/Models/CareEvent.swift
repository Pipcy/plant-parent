import Foundation
import SwiftData

enum CareEventType: String, CaseIterable, Identifiable {
    case water
    case fertilize
    case repot
    case propagate
    case separate
    case join

    var id: String { rawValue }

    static var careActions: [CareEventType] {
        [.water, .fertilize, .repot]
    }

    static var lifeEvents: [CareEventType] {
        [.propagate, .separate, .join]
    }

    var title: String {
        switch self {
        case .water: "Water"
        case .fertilize: "Feed"
        case .repot: "Repot"
        case .propagate: "Propagate"
        case .separate: "Separate"
        case .join: "Join Pot"
        }
    }

    var pastTenseTitle: String {
        switch self {
        case .water: "Watered"
        case .fertilize: "Fed"
        case .repot: "Repotted"
        case .propagate: "Propagated"
        case .separate: "Separated"
        case .join: "Joined pot"
        }
    }

    var systemImage: String {
        switch self {
        case .water: "drop.fill"
        case .fertilize: "leaf.fill"
        case .repot: "arrow.triangle.2.circlepath"
        case .propagate: "scissors"
        case .separate: "arrow.triangle.branch"
        case .join: "square.stack.3d.up"
        }
    }

    var isLifeEvent: Bool {
        Self.lifeEvents.contains(self)
    }

    var isSharedCare: Bool {
        self == .water || self == .fertilize
    }
}

@Model
final class CareEvent {
    var typeRawValue: String
    var date: Date
    var createdAt: Date
    var notes: String = ""
    var plant: Plant?

    init(
        type: CareEventType,
        date: Date = .now,
        notes: String = "",
        plant: Plant? = nil,
        createdAt: Date = .now
    ) {
        self.typeRawValue = type.rawValue
        self.date = date
        self.notes = notes
        self.plant = plant
        self.createdAt = createdAt
    }

    var type: CareEventType {
        get { CareEventType(rawValue: typeRawValue) ?? .water }
        set { typeRawValue = newValue.rawValue }
    }
}
