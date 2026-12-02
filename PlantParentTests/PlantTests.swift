import XCTest
import ImageIO
import SwiftData
@testable import PlantParent

final class PlantTests: XCTestCase {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        return calendar
    }

    func testDaysOwnedCountsCalendarDays() throws {
        let acquired = try XCTUnwrap(
            calendar.date(from: DateComponents(year: 2026, month: 10, day: 1))
        )
        let current = try XCTUnwrap(
            calendar.date(from: DateComponents(year: 2026, month: 10, day: 11))
        )
        let plant = Plant(name: "Fern", acquiredOn: acquired)

        XCTAssertEqual(plant.daysOwned(asOf: current, calendar: calendar), 10)
    }

    func testDaysOwnedDoesNotBecomeNegative() throws {
        let acquired = try XCTUnwrap(
            calendar.date(from: DateComponents(year: 2026, month: 10, day: 11))
        )
        let earlierDate = try XCTUnwrap(
            calendar.date(from: DateComponents(year: 2026, month: 10, day: 1))
        )
        let plant = Plant(name: "Fern", acquiredOn: acquired)

        XCTAssertEqual(plant.daysOwned(asOf: earlierDate, calendar: calendar), 0)
    }

    func testPlantStoresOptionalPurchasePrice() {
        let plant = Plant(name: "Fern", purchasePrice: 24.99)

        XCTAssertEqual(plant.purchasePrice, 24.99)
    }

    func testPlantDefaultsToIndoorAndActive() {
        let plant = Plant(name: "Fern")

        XCTAssertEqual(plant.location, .indoor)
        XCTAssertEqual(plant.status, .active)
        XCTAssertFalse(plant.isArchived)
        XCTAssertNil(plant.statusChangedOn)
        XCTAssertEqual(plant.origin, .purchased)
    }

    func testArchiveMarksDispositionAndRestoreClearsIt() throws {
        let archivedOn = try XCTUnwrap(
            calendar.date(from: DateComponents(year: 2026, month: 11, day: 5))
        )
        let plant = Plant(name: "Fern", location: .outdoor)

        plant.archive(as: .gifted, on: archivedOn)

        XCTAssertEqual(plant.status, .gifted)
        XCTAssertTrue(plant.isArchived)
        XCTAssertEqual(plant.statusChangedOn, archivedOn)
        XCTAssertEqual(plant.location, .outdoor)

        plant.restoreToCollection()

        XCTAssertEqual(plant.status, .active)
        XCTAssertFalse(plant.isArchived)
        XCTAssertNil(plant.statusChangedOn)
        XCTAssertEqual(plant.location, .outdoor)
    }

    func testArchiveIgnoresActiveStatus() {
        let plant = Plant(name: "Fern")

        plant.archive(as: .active)

        XCTAssertEqual(plant.status, .active)
        XCTAssertFalse(plant.isArchived)
        XCTAssertNil(plant.statusChangedOn)
    }

    func testMoveToTrashHoldsPlantUntilRestored() throws {
        let deletedOn = try XCTUnwrap(
            calendar.date(from: DateComponents(year: 2026, month: 12, day: 2))
        )
        let plant = Plant(name: "Fern", location: .indoor)

        plant.moveToTrash(on: deletedOn)

        XCTAssertTrue(plant.isDeleted)
        XCTAssertFalse(plant.isActive)
        XCTAssertFalse(plant.isArchived)
        XCTAssertEqual(plant.statusChangedOn, deletedOn)

        plant.restoreToCollection()

        XCTAssertTrue(plant.isActive)
        XCTAssertFalse(plant.isDeleted)
        XCTAssertNil(plant.statusChangedOn)
    }

    func testArchiveDeletePathDoesNotCountAsDispositionArchive() {
        let plant = Plant(name: "Fern")
        plant.moveToTrash()

        XCTAssertFalse(PlantStatus.archiveCases.contains(.deleted))
        XCTAssertFalse(plant.isArchived)
    }

    func testAverageWateringIntervalUsesGapsBetweenWateringDays() throws {
        let plant = Plant(name: "Fern")
        plant.careEvents = [
            CareEvent(type: .water, date: try date(2026, 10, 1)),
            CareEvent(type: .water, date: try date(2026, 10, 8)),
            CareEvent(type: .water, date: try date(2026, 10, 18)),
            CareEvent(type: .fertilize, date: try date(2026, 10, 8))
        ]

        XCTAssertEqual(plant.averageWateringInterval(calendar: calendar), 8.5)
    }

    func testAverageWateringIntervalIgnoresSameDayLogs() throws {
        let plant = Plant(name: "Fern")
        let morning = try XCTUnwrap(
            calendar.date(from: DateComponents(year: 2026, month: 10, day: 1, hour: 8))
        )
        let evening = try XCTUnwrap(
            calendar.date(from: DateComponents(year: 2026, month: 10, day: 1, hour: 20))
        )
        plant.careEvents = [
            CareEvent(type: .water, date: morning),
            CareEvent(type: .water, date: evening),
            CareEvent(type: .water, date: try date(2026, 10, 11))
        ]

        XCTAssertEqual(plant.averageWateringInterval(calendar: calendar), 10)
    }

    func testAverageWateringIntervalNeedsTwoWateringDays() {
        let plant = Plant(name: "Fern")
        XCTAssertNil(plant.averageWateringInterval(calendar: calendar))
        XCTAssertFalse(plant.isDueForWater(asOf: .now, calendar: calendar))

        plant.careEvents = [CareEvent(type: .water, date: Date(timeIntervalSince1970: 0))]

        XCTAssertNil(plant.averageWateringInterval(calendar: calendar))
        XCTAssertFalse(plant.isDueForWater(asOf: Date(timeIntervalSince1970: 86_400), calendar: calendar))
    }

    func testDueForWaterWhenDaysSinceWaterReachesAverage() throws {
        let plant = Plant(name: "Fern")
        plant.careEvents = [
            CareEvent(type: .water, date: try date(2026, 10, 1)),
            CareEvent(type: .water, date: try date(2026, 10, 8)),
            CareEvent(type: .water, date: try date(2026, 10, 15))
        ]

        let dayBefore = try date(2026, 10, 21)
        let dueDay = try date(2026, 10, 22)
        let dayAfter = try date(2026, 10, 23)

        XCTAssertEqual(plant.averageWateringInterval(calendar: calendar), 7)
        XCTAssertEqual(plant.daysSinceWater(asOf: dayBefore, calendar: calendar), 6)
        XCTAssertFalse(plant.isDueForWater(asOf: dayBefore, calendar: calendar))
        XCTAssertEqual(plant.daysSinceWater(asOf: dueDay, calendar: calendar), 7)
        XCTAssertTrue(plant.isDueForWater(asOf: dueDay, calendar: calendar))
        XCTAssertTrue(plant.isDueForWater(asOf: dayAfter, calendar: calendar))
    }

    func testLatestEventReturnsNewestMatchingType() throws {
        let plant = Plant(name: "Fern")
        let olderWatering = CareEvent(type: .water, date: Date(timeIntervalSince1970: 100))
        let fertilizing = CareEvent(type: .fertilize, date: Date(timeIntervalSince1970: 300))
        let newerWatering = CareEvent(type: .water, date: Date(timeIntervalSince1970: 200))
        plant.careEvents = [olderWatering, fertilizing, newerWatering]

        XCTAssertTrue(plant.latestEvent(of: .water) === newerWatering)
        XCTAssertTrue(plant.latestEvent(of: .fertilize) === fertilizing)
    }

    func testFertilizeUsesFeedWordingWithoutChangingPersistedValue() {
        XCTAssertEqual(CareEventType.fertilize.title, "Feed")
        XCTAssertEqual(CareEventType.fertilize.pastTenseTitle, "Fed")
        XCTAssertEqual(CareEventType.fertilize.rawValue, "fertilize")

        let event = CareEvent(type: .fertilize)
        XCTAssertEqual(event.typeRawValue, "fertilize")
        XCTAssertEqual(event.type, .fertilize)
    }

    func testRepotCareEventWordingAndPersistence() {
        XCTAssertEqual(CareEventType.repot.title, "Repot")
        XCTAssertEqual(CareEventType.repot.pastTenseTitle, "Repotted")
        XCTAssertEqual(CareEventType.repot.rawValue, "repot")

        let event = CareEvent(type: .repot)
        XCTAssertEqual(event.typeRawValue, "repot")
        XCTAssertEqual(event.type, .repot)
    }

    func testLifeEventTypesAreExcludedFromCareActions() {
        XCTAssertEqual(CareEventType.careActions, [.water, .fertilize, .repot])
        XCTAssertTrue(CareEventType.propagate.isLifeEvent)
        XCTAssertTrue(CareEventType.separate.isLifeEvent)
        XCTAssertTrue(CareEventType.join.isLifeEvent)
        XCTAssertTrue(CareEventType.water.isSharedCare)
        XCTAssertFalse(CareEventType.repot.isSharedCare)
    }

    func testCaptureDateUsesPhotoMetadataAndTimezone() throws {
        let metadata: [String: Any] = [
            kCGImagePropertyExifDictionary as String: [
                kCGImagePropertyExifDateTimeOriginal as String: "2024:06:15 08:30:00",
                kCGImagePropertyExifOffsetTimeOriginal as String: "-07:00"
            ]
        ]

        let captureDate = try XCTUnwrap(ImageMetadata.captureDate(from: metadata))
        var utcCalendar = Calendar(identifier: .gregorian)
        utcCalendar.timeZone = TimeZone(secondsFromGMT: 0)!
        let components = utcCalendar.dateComponents(
            [.year, .month, .day, .hour, .minute],
            from: captureDate
        )

        XCTAssertEqual(components.year, 2024)
        XCTAssertEqual(components.month, 6)
        XCTAssertEqual(components.day, 15)
        XCTAssertEqual(components.hour, 15)
        XCTAssertEqual(components.minute, 30)
    }

    @MainActor
    func testSharedPotWateringLogsForAllMates() throws {
        let context = try makeContext()
        let fern = Plant(name: "Fern")
        let pothos = Plant(name: "Pothos")
        context.insert(fern)
        context.insert(pothos)

        PlantRelationshipActions.placeInPot(pothos, with: fern, in: context)

        XCTAssertTrue(fern.sharesPot)
        XCTAssertTrue(pothos.sharesPot)
        XCTAssertEqual(fern.potMates.map(\.name), ["Pothos"])

        let events = PlantRelationshipActions.logCare(.water, for: fern, in: context)

        XCTAssertEqual(events.count, 2)
        XCTAssertEqual(fern.careEvents.filter { $0.type == .water }.count, 1)
        XCTAssertEqual(pothos.careEvents.filter { $0.type == .water }.count, 1)
        XCTAssertTrue(events.allSatisfy { $0.notes.contains("Shared pot") })
    }

    @MainActor
    func testRepotDoesNotFanOutToPotMates() throws {
        let context = try makeContext()
        let fern = Plant(name: "Fern")
        let pothos = Plant(name: "Pothos")
        context.insert(fern)
        context.insert(pothos)
        PlantRelationshipActions.placeInPot(pothos, with: fern, in: context)

        let events = PlantRelationshipActions.logCare(.repot, for: fern, in: context)

        XCTAssertEqual(events.count, 1)
        XCTAssertEqual(fern.careEvents.filter { $0.type == .repot }.count, 1)
        XCTAssertTrue(pothos.careEvents.filter { $0.type == .repot }.isEmpty)
    }

    @MainActor
    func testPropagateCreatesLineageAndLifeEvents() throws {
        let context = try makeContext()
        let parent = Plant(name: "Monstera", species: "Monstera deliciosa", location: .indoor)
        context.insert(parent)

        let cutting = PlantRelationshipActions.propagate(
            from: parent,
            name: "Monstera cutting",
            origin: .cutting,
            in: context
        )

        XCTAssertEqual(cutting.parentPlant?.name, "Monstera")
        XCTAssertEqual(cutting.origin, .cutting)
        XCTAssertEqual(cutting.species, parent.species)
        XCTAssertEqual(cutting.location, .indoor)
        XCTAssertEqual(cutting.propagatedOn, cutting.acquiredOn)
        XCTAssertTrue(parent.offspring.contains { $0.persistentModelID == cutting.persistentModelID })
        XCTAssertEqual(parent.careEvents.filter { $0.type == .propagate }.count, 1)
        XCTAssertEqual(cutting.careEvents.filter { $0.type == .propagate }.count, 1)
        XCTAssertFalse(cutting.sharesPot)
    }

    @MainActor
    func testDivisionInheritsMotherAcquiredDateAndStoresPropagatedOn() throws {
        let context = try makeContext()
        let motherAcquired = try date(2024, 3, 15)
        let dividedOn = try date(2026, 12, 1)
        let parent = Plant(name: "Snake Plant", acquiredOn: motherAcquired, location: .indoor)
        context.insert(parent)

        let division = PlantRelationshipActions.propagate(
            from: parent,
            name: "Snake Plant division",
            origin: .division,
            propagatedOn: dividedOn,
            in: context
        )

        XCTAssertEqual(division.origin, .division)
        XCTAssertEqual(division.acquiredOn, motherAcquired)
        XCTAssertEqual(division.propagatedOn, dividedOn)
        XCTAssertEqual(division.parentPlant?.name, "Snake Plant")
        XCTAssertEqual(
            division.careEvents.first { $0.type == .propagate }?.date,
            dividedOn
        )
    }

    @MainActor
    func testSeparateRemovesFromSharedPotAndLogsEvent() throws {
        let context = try makeContext()
        let fern = Plant(name: "Fern")
        let pothos = Plant(name: "Pothos")
        context.insert(fern)
        context.insert(pothos)
        PlantRelationshipActions.placeInPot(pothos, with: fern, in: context)

        PlantRelationshipActions.separate(pothos, in: context)

        XCTAssertFalse(pothos.sharesPot)
        XCTAssertNil(pothos.container)
        XCTAssertFalse(fern.sharesPot)
        XCTAssertEqual(pothos.careEvents.filter { $0.type == .separate }.count, 1)
        XCTAssertEqual(fern.careEvents.filter { $0.type == .separate }.count, 1)
    }

    @MainActor
    func testJoinAndRejoinPreserveIdentity() throws {
        let context = try makeContext()
        let parent = Plant(name: "Monstera")
        context.insert(parent)

        let cutting = PlantRelationshipActions.propagate(
            from: parent,
            name: "Cutting",
            in: context
        )

        PlantRelationshipActions.join(cutting, intoPotWith: parent, in: context)

        XCTAssertTrue(cutting.sharesPot)
        XCTAssertEqual(cutting.potMates.map(\.name), ["Monstera"])
        XCTAssertEqual(cutting.parentPlant?.name, "Monstera")
        XCTAssertEqual(cutting.careEvents.filter { $0.type == .join }.count, 1)
        XCTAssertEqual(parent.careEvents.filter { $0.type == .join }.count, 1)

        // Progress-style history stays on each plant independently.
        XCTAssertEqual(cutting.careEvents.filter { $0.type == .propagate }.count, 1)
        XCTAssertEqual(parent.careEvents.filter { $0.type == .propagate }.count, 1)
    }

    func testAssociationGridPlacesOpenSlotAfterOccupiedTiles() {
        let columns = 3
        let first = AssociationLayout.gridPoint(slot: 0, columns: columns)
        let second = AssociationLayout.gridPoint(slot: 1, columns: columns)
        let next = AssociationLayout.nextOpenSlot(occupied: [first], columns: columns)

        XCTAssertEqual(next.x, second.x, accuracy: 0.01)
        XCTAssertEqual(next.y, second.y, accuracy: 0.01)
        XCTAssertGreaterThan(second.x, first.x)
    }

    func testAssociationColumnsFitTheAvailableWidth() {
        let stride = AssociationLayout.tileSize + AssociationLayout.spacing
        let width = AssociationLayout.spacing + stride * 4

        XCTAssertEqual(AssociationLayout.columns(forWidth: width), 4)
        XCTAssertEqual(AssociationLayout.columns(forWidth: 10), 1)
    }

    private func date(_ year: Int, _ month: Int, _ day: Int) throws -> Date {
        try XCTUnwrap(calendar.date(from: DateComponents(year: year, month: month, day: day)))
    }

    @MainActor
    private func makeContext() throws -> ModelContext {
        let schema = Schema([
            Plant.self,
            CareEvent.self,
            ProgressPhoto.self,
            PlantContainer.self
        ])
        let configuration = ModelConfiguration(isStoredInMemoryOnly: true)
        let container = try ModelContainer(for: schema, configurations: configuration)
        return ModelContext(container)
    }
}
