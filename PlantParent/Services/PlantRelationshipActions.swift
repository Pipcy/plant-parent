import Foundation
import SwiftData

enum PlantRelationshipActions {
    /// Logs care for this plant, and for pot mates when the action is shared (water/feed).
    @discardableResult
    static func logCare(
        _ type: CareEventType,
        for plant: Plant,
        on date: Date = .now,
        notes: String = "",
        in context: ModelContext,
        shareWithPotMates: Bool = true
    ) -> [CareEvent] {
        let targets: [Plant]
        if shareWithPotMates,
           type.isSharedCare,
           let container = plant.container,
           container.sharesCare {
            targets = container.activePlants
        } else {
            targets = [plant]
        }

        let sharedNote: String
        if targets.count > 1 {
            let names = targets.map(\.name).sorted()
            sharedNote = notes.isEmpty
                ? "Shared pot: \(names.joined(separator: ", "))"
                : notes
        } else {
            sharedNote = notes
        }

        return targets.map { target in
            let event = CareEvent(type: type, date: date, notes: sharedNote, plant: target)
            context.insert(event)
            target.careEvents.append(event)
            return event
        }
    }

    /// Creates a cutting (or division) from `source`, preserving lineage and logging life events.
    /// Divisions inherit the mother's acquired date; `propagatedOn` stores when the split happened.
    @discardableResult
    static func propagate(
        from source: Plant,
        name: String,
        origin: PlantOrigin = .cutting,
        propagatedOn: Date = .now,
        notes: String = "",
        in context: ModelContext
    ) -> Plant {
        let acquiredOn = origin == .division ? source.acquiredOn : propagatedOn
        let offspring = Plant(
            name: name,
            species: source.species,
            scientificName: source.scientificName,
            acquiredOn: acquiredOn,
            propagatedOn: propagatedOn,
            notes: notes,
            location: source.location,
            origin: origin,
            parentPlant: source
        )
        context.insert(offspring)

        let parentEvent = CareEvent(
            type: .propagate,
            date: propagatedOn,
            notes: "Created \(name)",
            plant: source
        )
        context.insert(parentEvent)
        source.careEvents.append(parentEvent)

        let childEvent = CareEvent(
            type: .propagate,
            date: propagatedOn,
            notes: "From \(source.name)",
            plant: offspring
        )
        context.insert(childEvent)
        offspring.careEvents.append(childEvent)

        return offspring
    }

    /// Moves `plant` out of a shared pot into its own home and logs the separation.
    static func separate(
        _ plant: Plant,
        on date: Date = .now,
        in context: ModelContext
    ) {
        guard let container = plant.container, container.sharesCare else { return }

        let mateNames = plant.potMates.map(\.name).sorted().joined(separator: ", ")
        plant.container = nil
        cleanupIfEmpty(container, in: context)

        let event = CareEvent(
            type: .separate,
            date: date,
            notes: mateNames.isEmpty ? "" : "Left pot with \(mateNames)",
            plant: plant
        )
        context.insert(event)
        plant.careEvents.append(event)

        for mate in container.activePlants {
            let mateEvent = CareEvent(
                type: .separate,
                date: date,
                notes: "\(plant.name) left the pot",
                plant: mate
            )
            context.insert(mateEvent)
            mate.careEvents.append(mateEvent)
        }
    }

    /// Puts `plant` into the same pot as `host` (creating a container if needed).
    static func join(
        _ plant: Plant,
        intoPotWith host: Plant,
        on date: Date = .now,
        in context: ModelContext
    ) {
        guard plant.persistentModelID != host.persistentModelID else { return }

        let previousContainer = plant.container
        let container: PlantContainer
        if let existing = host.container {
            container = existing
        } else {
            container = PlantContainer()
            context.insert(container)
            host.container = container
        }

        plant.container = container
        if let previousContainer,
           previousContainer.persistentModelID != container.persistentModelID {
            cleanupIfEmpty(previousContainer, in: context)
        }

        let joinNoteForPlant = "Joined pot with \(host.name)"
        let plantEvent = CareEvent(
            type: .join,
            date: date,
            notes: joinNoteForPlant,
            plant: plant
        )
        context.insert(plantEvent)
        plant.careEvents.append(plantEvent)

        let hostEvent = CareEvent(
            type: .join,
            date: date,
            notes: "\(plant.name) joined the pot",
            plant: host
        )
        context.insert(hostEvent)
        host.careEvents.append(hostEvent)
    }

    /// Places a newly created plant into the same pot as an existing one.
    static func placeInPot(
        _ plant: Plant,
        with host: Plant,
        in context: ModelContext
    ) {
        guard plant.persistentModelID != host.persistentModelID else { return }

        let container: PlantContainer
        if let existing = host.container {
            container = existing
        } else {
            container = PlantContainer()
            context.insert(container)
            host.container = container
        }
        plant.container = container
    }

    static func cleanupIfEmpty(_ container: PlantContainer, in context: ModelContext) {
        if container.plants.isEmpty {
            context.delete(container)
        }
    }
}
