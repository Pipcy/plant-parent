import SwiftData
import SwiftUI

enum PlantBrowseMode: String, CaseIterable, Identifiable {
    case list
    case bento
    case association

    var id: String { rawValue }

    var title: String {
        switch self {
        case .list: "List"
        case .bento: "Bento"
        case .association: "Visual Association"
        }
    }

    var systemImage: String {
        switch self {
        case .list: "list.bullet"
        case .bento: "square.grid.2x2"
        case .association: "square.grid.3x3"
        }
    }
}

struct PlantListView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \Plant.acquiredOn, order: .reverse) private var plants: [Plant]
    @AppStorage("plantBrowseMode") private var browseMode: PlantBrowseMode = .bento
    @State private var selectedLocation: PlantLocation = .indoor
    @State private var isAddingPlant = false

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                Picker("Location", selection: $selectedLocation) {
                    ForEach(PlantLocation.allCases) { location in
                        Text(location.title).tag(location)
                    }
                }
                .pickerStyle(.segmented)
                .padding(.horizontal)
                .padding(.vertical, 10)
                .accessibilityLabel("Plant location")

                Group {
                    if filteredPlants.isEmpty {
                        ContentUnavailableView {
                            Label(emptyTitle, systemImage: selectedLocation.systemImage)
                        } description: {
                            Text(emptyDescription)
                        } actions: {
                            Button("Add Plant") {
                                isAddingPlant = true
                            }
                            .buttonStyle(.borderedProminent)
                            .tint(.green)
                        }
                    } else {
                        switch browseMode {
                        case .list:
                            plantList
                        case .bento:
                            plantBento
                        case .association:
                            PlantAssociationCanvas(plants: filteredPlants, location: selectedLocation)
                        }
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .navigationTitle("My Plants")
            .navigationDestination(for: Plant.self) { plant in
                PlantDetailView(plant: plant)
            }
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    NavigationLink {
                        ArchiveListView()
                    } label: {
                        Label("Archive", systemImage: "archivebox")
                    }
                    .accessibilityLabel("Archive")
                }

                ToolbarItemGroup(placement: .primaryAction) {
                    Menu {
                        Picker("View Mode", selection: $browseMode) {
                            ForEach(PlantBrowseMode.allCases) { mode in
                                Label(mode.title, systemImage: mode.systemImage)
                                    .tag(mode)
                            }
                        }
                    } label: {
                        Label("View Mode", systemImage: browseMode.systemImage)
                    }
                    .accessibilityLabel("View mode")
                    .accessibilityValue(browseMode.title)

                    Button {
                        isAddingPlant = true
                    } label: {
                        Label("Add Plant", systemImage: "plus")
                    }
                }
            }
            .sheet(isPresented: $isAddingPlant) {
                NavigationStack {
                    PlantFormView(defaultLocation: selectedLocation)
                }
            }
        }
        .tint(.green)
    }

    private let columns = [
        GridItem(.flexible(), spacing: 8),
        GridItem(.flexible(), spacing: 8)
    ]

    private var plantList: some View {
        List {
            ForEach(filteredPlants) { plant in
                NavigationLink(value: plant) {
                    PlantRowView(plant: plant)
                }
            }
            .onDelete(perform: deletePlants)
        }
        .listStyle(.insetGrouped)
    }

    private var plantBento: some View {
        ScrollView {
            LazyVGrid(columns: columns, spacing: 8) {
                ForEach(filteredPlants) { plant in
                    PlantBentoTile(plant: plant) {
                        PlantRelationshipActions.logCare(.water, for: plant, in: modelContext)
                    }
                    .contextMenu {
                        Button("Delete", systemImage: "trash", role: .destructive) {
                            plant.moveToTrash()
                        }
                    }
                }
            }
            .padding(.horizontal, 12)
            .padding(.bottom, 12)
        }
        .background(Color(.systemGroupedBackground))
    }

    private var filteredPlants: [Plant] {
        plants
            .filter { $0.status == .active && $0.location == selectedLocation }
            .sorted { $0.acquiredOn > $1.acquiredOn }
    }

    private var emptyTitle: String {
        switch selectedLocation {
        case .indoor: "No Indoor Plants Yet"
        case .outdoor: "No Outdoor Plants Yet"
        }
    }

    private var emptyDescription: String {
        switch selectedLocation {
        case .indoor: "Add an indoor plant to start tracking its care."
        case .outdoor: "Add an outdoor plant to keep lighter tabs on it."
        }
    }

    private func deletePlants(at offsets: IndexSet) {
        for index in offsets {
            filteredPlants[index].moveToTrash()
        }
    }
}

#Preview {
    PlantListView()
        .modelContainer(
            for: [Plant.self, CareEvent.self, ProgressPhoto.self, PlantContainer.self],
            inMemory: true
        )
}
