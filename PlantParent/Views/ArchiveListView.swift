import SwiftData
import SwiftUI

struct ArchiveListView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \Plant.name) private var plants: [Plant]
    @State private var plantPendingPermanentDelete: Plant?

    var body: some View {
        Group {
            if archivedPlants.isEmpty && deletedPlants.isEmpty {
                ContentUnavailableView {
                    Label("No Archived Plants", systemImage: "archivebox")
                } description: {
                    Text("Plants marked dead, sold, or gifted, and plants you delete, will show up here.")
                }
            } else {
                List {
                    if !archivedPlants.isEmpty {
                        Section {
                            ForEach(archivedPlants) { plant in
                                NavigationLink {
                                    PlantDetailView(plant: plant)
                                } label: {
                                    ArchivePlantRowView(plant: plant)
                                }
                            }
                            .onDelete(perform: moveArchivedToTrash)
                        } header: {
                            Text("Archived")
                        }
                    }

                    if !deletedPlants.isEmpty {
                        Section {
                            ForEach(deletedPlants) { plant in
                                NavigationLink {
                                    PlantDetailView(plant: plant)
                                } label: {
                                    ArchivePlantRowView(plant: plant)
                                }
                                .swipeActions(edge: .leading) {
                                    Button("Restore") {
                                        plant.restoreToCollection()
                                    }
                                    .tint(.green)
                                }
                                .swipeActions(edge: .trailing) {
                                    Button("Delete Forever", role: .destructive) {
                                        plantPendingPermanentDelete = plant
                                    }
                                }
                            }
                        } header: {
                            Text("Recently Deleted")
                        } footer: {
                            Text("Deleted plants stay here until you restore them or delete them forever.")
                        }
                    }
                }
                .listStyle(.insetGrouped)
            }
        }
        .navigationTitle("Archive")
        .confirmationDialog(
            plantPendingPermanentDelete.map { "Delete \($0.name) forever?" } ?? "Delete forever?",
            isPresented: Binding(
                get: { plantPendingPermanentDelete != nil },
                set: { if !$0 { plantPendingPermanentDelete = nil } }
            ),
            titleVisibility: .visible
        ) {
            Button("Delete Forever", role: .destructive) {
                if let plant = plantPendingPermanentDelete {
                    permanentlyDelete(plant)
                    plantPendingPermanentDelete = nil
                }
            }
        } message: {
            Text("This also deletes all of its care history and progress photos. This cannot be undone.")
        }
    }

    private var archivedPlants: [Plant] {
        plants
            .filter(\.isArchived)
            .sorted(by: archiveSort)
    }

    private var deletedPlants: [Plant] {
        plants
            .filter(\.isDeleted)
            .sorted(by: archiveSort)
    }

    private func archiveSort(_ lhs: Plant, _ rhs: Plant) -> Bool {
        switch (lhs.statusChangedOn, rhs.statusChangedOn) {
        case let (left?, right?):
            if left != right {
                return left > right
            }
            return lhs.name.localizedCaseInsensitiveCompare(rhs.name) == .orderedAscending
        case (_?, nil):
            return true
        case (nil, _?):
            return false
        case (nil, nil):
            return lhs.name.localizedCaseInsensitiveCompare(rhs.name) == .orderedAscending
        }
    }

    private func moveArchivedToTrash(at offsets: IndexSet) {
        for index in offsets {
            archivedPlants[index].moveToTrash()
        }
    }

    private func permanentlyDelete(_ plant: Plant) {
        let container = plant.container
        modelContext.delete(plant)
        if let container {
            PlantRelationshipActions.cleanupIfEmpty(container, in: modelContext)
        }
    }
}

private struct ArchivePlantRowView: View {
    let plant: Plant

    var body: some View {
        HStack(spacing: 14) {
            PlantPhotoView(data: plant.photoData, size: 56)

            VStack(alignment: .leading, spacing: 4) {
                Text(plant.name)
                    .font(.headline)

                if !plant.species.isEmpty {
                    Text(plant.species)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }

                Text(plant.status.title)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(.quaternary, in: Capsule())
            }

            Spacer(minLength: 8)
        }
        .padding(.vertical, 2)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(accessibilityLabel)
    }

    private var accessibilityLabel: String {
        var parts = [plant.name, plant.status.title]
        if !plant.species.isEmpty {
            parts.insert(plant.species, at: 1)
        }
        return parts.joined(separator: ", ")
    }
}

#Preview {
    NavigationStack {
        ArchiveListView()
    }
    .modelContainer(
            for: [Plant.self, CareEvent.self, ProgressPhoto.self, PlantContainer.self],
            inMemory: true
        )
}
