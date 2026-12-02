import Foundation
import SwiftData

enum PlantLocation: String, CaseIterable, Identifiable {
    case indoor
    case outdoor

    var id: String { rawValue }

    var title: String {
        switch self {
        case .indoor: "Indoor"
        case .outdoor: "Outdoor"
        }
    }

    var systemImage: String {
        switch self {
        case .indoor: "house.fill"
        case .outdoor: "sun.max.fill"
        }
    }
}

enum PlantStatus: String, CaseIterable, Identifiable {
    case active
    case dead
    case sold
    case gifted
    case deleted

    var id: String { rawValue }

    var title: String {
        switch self {
        case .active: "Active"
        case .dead: "Dead"
        case .sold: "Sold"
        case .gifted: "Gifted"
        case .deleted: "Deleted"
        }
    }

    static var archiveCases: [PlantStatus] {
        [.dead, .sold, .gifted]
    }
}

@Model
final class Plant {
    var name: String
    var species: String = ""
    var scientificName: String = ""
    var speciesReferenceID: Int?
    var acquiredOn: Date
    /// When this plant was taken as a cutting or split by division. Nil for purchased plants.
    var propagatedOn: Date? = nil
    var purchasePrice: Double?
    var plantNotes: String
    var careInstructions: String = ""
    @Attribute(.externalStorage) var photoData: Data?
    var createdAt: Date
    var locationRawValue: String = PlantLocation.indoor.rawValue
    var statusRawValue: String = PlantStatus.active.rawValue
    var statusChangedOn: Date?
    var originRawValue: String = PlantOrigin.purchased.rawValue
    var associationX: Double? = nil
    var associationY: Double? = nil
    var associationZ: Int = 0

    var container: PlantContainer?

    var parentPlant: Plant?

    @Relationship(deleteRule: .nullify, inverse: \Plant.parentPlant)
    var offspring: [Plant] = []

    @Relationship(deleteRule: .cascade, inverse: \CareEvent.plant)
    var careEvents: [CareEvent] = []

    @Relationship(deleteRule: .cascade, inverse: \ProgressPhoto.plant)
    var progressPhotos: [ProgressPhoto] = []

    init(
        name: String,
        species: String = "",
        scientificName: String = "",
        speciesReferenceID: Int? = nil,
        acquiredOn: Date = .now,
        propagatedOn: Date? = nil,
        purchasePrice: Double? = nil,
        notes: String = "",
        careInstructions: String = "",
        photoData: Data? = nil,
        createdAt: Date = .now,
        location: PlantLocation = .indoor,
        status: PlantStatus = .active,
        statusChangedOn: Date? = nil,
        origin: PlantOrigin = .purchased,
        parentPlant: Plant? = nil,
        container: PlantContainer? = nil
    ) {
        self.name = name
        self.species = species
        self.scientificName = scientificName
        self.speciesReferenceID = speciesReferenceID
        self.acquiredOn = acquiredOn
        self.propagatedOn = propagatedOn
        self.purchasePrice = purchasePrice
        self.plantNotes = notes
        self.careInstructions = careInstructions
        self.photoData = photoData
        self.createdAt = createdAt
        self.locationRawValue = location.rawValue
        self.statusRawValue = status.rawValue
        self.statusChangedOn = statusChangedOn
        self.originRawValue = origin.rawValue
        self.parentPlant = parentPlant
        self.container = container
    }

    var location: PlantLocation {
        get { PlantLocation(rawValue: locationRawValue) ?? .indoor }
        set { locationRawValue = newValue.rawValue }
    }

    var status: PlantStatus {
        get { PlantStatus(rawValue: statusRawValue) ?? .active }
        set { statusRawValue = newValue.rawValue }
    }

    var origin: PlantOrigin {
        get { PlantOrigin(rawValue: originRawValue) ?? .purchased }
        set { originRawValue = newValue.rawValue }
    }

    var isActive: Bool {
        status == .active
    }

    var isDeleted: Bool {
        status == .deleted
    }

    var isArchived: Bool {
        PlantStatus.archiveCases.contains(status)
    }

    var potMates: [Plant] {
        guard let container else { return [] }
        return container.activePlants.filter { $0.persistentModelID != persistentModelID }
    }

    var sharesPot: Bool {
        !potMates.isEmpty
    }

    var daysOwned: Int {
        daysOwned(asOf: .now)
    }

    func daysOwned(asOf date: Date, calendar: Calendar = .current) -> Int {
        let start = calendar.startOfDay(for: acquiredOn)
        let end = calendar.startOfDay(for: date)
        return max(0, calendar.dateComponents([.day], from: start, to: end).day ?? 0)
    }

    var daysSinceWater: Int? {
        daysSinceWater(asOf: .now)
    }

    func daysSinceWater(asOf date: Date, calendar: Calendar = .current) -> Int? {
        guard let lastWatered = latestEvent(of: .water)?.date else {
            return nil
        }

        let start = calendar.startOfDay(for: lastWatered)
        let end = calendar.startOfDay(for: date)
        return max(0, calendar.dateComponents([.day], from: start, to: end).day ?? 0)
    }

    /// Mean calendar-day gap between distinct watering days.
    /// Same-day logs count as one watering. Needs at least two watering days.
    func averageWateringInterval(calendar: Calendar = .current) -> Double? {
        let wateringDays = Set(
            careEvents
                .filter { $0.type == .water }
                .map { calendar.startOfDay(for: $0.date) }
        ).sorted()

        guard wateringDays.count >= 2 else { return nil }

        let intervals = zip(wateringDays, wateringDays.dropFirst()).compactMap { earlier, later in
            calendar.dateComponents([.day], from: earlier, to: later).day
        }.filter { $0 > 0 }

        guard !intervals.isEmpty else { return nil }
        return Double(intervals.reduce(0, +)) / Double(intervals.count)
    }

    var isDueForWater: Bool {
        isDueForWater(asOf: .now)
    }

    func isDueForWater(asOf date: Date, calendar: Calendar = .current) -> Bool {
        guard
            let days = daysSinceWater(asOf: date, calendar: calendar),
            let average = averageWateringInterval(calendar: calendar)
        else {
            return false
        }
        return Double(days) >= average
    }

    func latestEvent(of type: CareEventType) -> CareEvent? {
        careEvents
            .filter { $0.type == type }
            .max { $0.date < $1.date }
    }

    func archive(as newStatus: PlantStatus, on date: Date = .now) {
        guard PlantStatus.archiveCases.contains(newStatus) else { return }
        status = newStatus
        statusChangedOn = date
    }

    func moveToTrash(on date: Date = .now) {
        status = .deleted
        statusChangedOn = date
    }

    func restoreToCollection() {
        status = .active
        statusChangedOn = nil
    }
}
