import PhotosUI
import SwiftData
import SwiftUI

struct PlantFormView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \Plant.name) private var allPlants: [Plant]

    private let plant: Plant?
    @State private var name: String
    @State private var species: String
    @State private var scientificName: String
    @State private var location: PlantLocation
    @State private var acquiredOn: Date
    @State private var propagatedOn: Date
    @State private var purchasePriceText: String
    @State private var notes: String
    @State private var photoData: Data?
    @State private var selectedPhoto: PhotosPickerItem?
    @State private var sharePotWithID: PersistentIdentifier?

    init(plant: Plant? = nil, defaultLocation: PlantLocation = .indoor) {
        self.plant = plant
        _name = State(initialValue: plant?.name ?? "")
        _species = State(initialValue: plant?.species ?? "")
        _scientificName = State(initialValue: plant?.scientificName ?? "")
        _location = State(initialValue: plant?.location ?? defaultLocation)
        _acquiredOn = State(initialValue: plant?.acquiredOn ?? .now)
        _propagatedOn = State(initialValue: plant?.propagatedOn ?? plant?.acquiredOn ?? .now)
        _purchasePriceText = State(
            initialValue: plant?.purchasePrice?.formatted(
                .number.precision(.fractionLength(0...2))
            ) ?? ""
        )
        _notes = State(initialValue: plant?.plantNotes ?? "")
        _photoData = State(initialValue: plant?.photoData)
    }

    var body: some View {
        Form {
            Section {
                HStack {
                    Spacer()
                    PlantPhotoView(data: photoData, size: 140)
                    Spacer()
                }
                .listRowBackground(Color.clear)

                PhotosPicker(selection: $selectedPhoto, matching: .images) {
                    Label(
                        photoData == nil ? "Choose Photo" : "Change Photo",
                        systemImage: "photo"
                    )
                }

                if photoData != nil {
                    Button("Remove Photo", role: .destructive) {
                        photoData = nil
                        selectedPhoto = nil
                    }
                }
            }

            Section("Plant") {
                TextField("Name", text: $name)
                    .textInputAutocapitalization(.words)

                TextField("Species", text: $species)
                    .textInputAutocapitalization(.words)

                TextField("Scientific Name (Optional)", text: $scientificName)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()

                Picker("Location", selection: $location) {
                    ForEach(PlantLocation.allCases) { option in
                        Label(option.title, systemImage: option.systemImage)
                            .tag(option)
                    }
                }

                DatePicker(
                    "Date Acquired",
                    selection: $acquiredOn,
                    in: ...Date.now,
                    displayedComponents: .date
                )

                if showsPropagationDate {
                    DatePicker(
                        plant?.origin == .division ? "Divided On" : "Propagated On",
                        selection: $propagatedOn,
                        in: ...Date.now,
                        displayedComponents: .date
                    )
                }

                TextField("Purchase Price", text: $purchasePriceText)
                    .keyboardType(.decimalPad)
            }

            if plant == nil, !potShareCandidates.isEmpty {
                Section("Shared Pot") {
                    Picker("Share pot with", selection: $sharePotWithID) {
                        Text("None — own pot").tag(nil as PersistentIdentifier?)
                        ForEach(potShareCandidates) { candidate in
                            Text(candidate.name).tag(candidate.persistentModelID as PersistentIdentifier?)
                        }
                    }
                    Text("Choose an existing plant if this one lives in the same pot and is watered together.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }

            Section("Notes") {
                TextField("Optional notes", text: $notes, axis: .vertical)
                    .lineLimit(3...8)
            }
        }
        .navigationTitle(plant == nil ? "Add Plant" : "Edit Plant")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Cancel") {
                    dismiss()
                }
            }

            ToolbarItem(placement: .confirmationAction) {
                Button("Save", action: save)
                    .disabled(trimmedName.isEmpty || !isPriceValid)
            }
        }
        .onChange(of: selectedPhoto) {
            loadSelectedPhoto()
        }
    }

    private var showsPropagationDate: Bool {
        guard let plant else { return false }
        return plant.origin == .cutting || plant.origin == .division || plant.propagatedOn != nil
    }

    private var potShareCandidates: [Plant] {
        allPlants.filter { $0.status == .active && $0.location == location }
    }

    private var trimmedName: String {
        name.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var parsedPurchasePrice: Double? {
        let text = purchasePriceText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return nil }

        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.locale = .current
        return formatter.number(from: text)?.doubleValue
    }

    private var isPriceValid: Bool {
        purchasePriceText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            || (parsedPurchasePrice.map { $0 >= 0 } ?? false)
    }

    private func save() {
        if let plant {
            plant.name = trimmedName
            plant.species = species.trimmingCharacters(in: .whitespacesAndNewlines)
            plant.scientificName = scientificName.trimmingCharacters(in: .whitespacesAndNewlines)
            plant.speciesReferenceID = nil
            plant.location = location
            plant.acquiredOn = acquiredOn
            if showsPropagationDate {
                plant.propagatedOn = propagatedOn
            }
            plant.purchasePrice = parsedPurchasePrice
            plant.plantNotes = notes.trimmingCharacters(in: .whitespacesAndNewlines)
            plant.photoData = photoData
        } else {
            let newPlant = Plant(
                name: trimmedName,
                species: species.trimmingCharacters(in: .whitespacesAndNewlines),
                scientificName: scientificName.trimmingCharacters(in: .whitespacesAndNewlines),
                acquiredOn: acquiredOn,
                purchasePrice: parsedPurchasePrice,
                notes: notes.trimmingCharacters(in: .whitespacesAndNewlines),
                photoData: photoData,
                location: location
            )
            modelContext.insert(newPlant)

            if let sharePotWithID,
               let host = potShareCandidates.first(where: { $0.persistentModelID == sharePotWithID }) {
                PlantRelationshipActions.placeInPot(newPlant, with: host, in: modelContext)
            }
        }

        dismiss()
    }

    private func loadSelectedPhoto() {
        guard let selectedPhoto else { return }

        Task {
            if let data = try? await selectedPhoto.loadTransferable(type: Data.self) {
                await MainActor.run {
                    photoData = data
                }
            }
        }
    }
}
