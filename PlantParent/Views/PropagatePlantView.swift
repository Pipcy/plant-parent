import SwiftData
import SwiftUI

struct PropagatePlantView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    let source: Plant

    @State private var name: String
    @State private var origin: PlantOrigin = .cutting
    @State private var propagatedOn = Date.now
    @State private var notes = ""

    init(source: Plant) {
        self.source = source
        _name = State(initialValue: "\(source.name) cutting")
    }

    var body: some View {
        Form {
            Section {
                Text("Creates a new plant linked to \(source.name). Care history and photos stay on each plant.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }

            Section("New Plant") {
                TextField("Name", text: $name)
                    .textInputAutocapitalization(.words)

                Picker("Origin", selection: $origin) {
                    Text(PlantOrigin.cutting.title).tag(PlantOrigin.cutting)
                    Text(PlantOrigin.division.title).tag(PlantOrigin.division)
                }

                DatePicker(
                    eventDateLabel,
                    selection: $propagatedOn,
                    in: ...Date.now,
                    displayedComponents: .date
                )

                if origin == .division {
                    LabeledContent("Date Acquired") {
                        Text(
                            source.acquiredOn,
                            format: .dateTime.month(.abbreviated).day().year()
                        )
                        .foregroundStyle(.secondary)
                    }
                    Text("Divisions keep \(source.name)’s acquired date. The date above is when you split it.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }

            Section("Notes") {
                TextField("Optional notes", text: $notes, axis: .vertical)
                    .lineLimit(2...5)
            }
        }
        .navigationTitle("Propagate")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Cancel") {
                    dismiss()
                }
            }

            ToolbarItem(placement: .confirmationAction) {
                Button("Create", action: save)
                    .disabled(trimmedName.isEmpty)
            }
        }
        .onChange(of: origin) { _, newOrigin in
            updateDefaultName(for: newOrigin)
        }
    }

    private var eventDateLabel: String {
        switch origin {
        case .division: "Divided On"
        case .cutting, .purchased: "Started"
        }
    }

    private var trimmedName: String {
        name.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func updateDefaultName(for newOrigin: PlantOrigin) {
        let cuttingDefault = "\(source.name) cutting"
        let divisionDefault = "\(source.name) division"
        if name == cuttingDefault || name == divisionDefault || name.isEmpty {
            name = newOrigin == .division ? divisionDefault : cuttingDefault
        }
    }

    private func save() {
        _ = PlantRelationshipActions.propagate(
            from: source,
            name: trimmedName,
            origin: origin,
            propagatedOn: propagatedOn,
            notes: notes.trimmingCharacters(in: .whitespacesAndNewlines),
            in: modelContext
        )
        dismiss()
    }
}
