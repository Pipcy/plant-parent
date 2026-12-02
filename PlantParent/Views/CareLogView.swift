import SwiftData
import SwiftUI

struct CareLogView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    let plant: Plant
    @State private var type: CareEventType
    @State private var date = Date.now

    init(plant: Plant, initialType: CareEventType) {
        self.plant = plant
        let initial = CareEventType.careActions.contains(initialType) ? initialType : .water
        _type = State(initialValue: initial)
    }

    var body: some View {
        Form {
            Section("Care Type") {
                Picker("Care Type", selection: $type) {
                    ForEach(CareEventType.careActions) { type in
                        Label(type.title, systemImage: type.systemImage)
                            .tag(type)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
            }

            if type.isSharedCare, plant.sharesPot {
                Section {
                    Label(
                        "This will also log for \(plant.potMates.map(\.name).joined(separator: ", ")) in the same pot.",
                        systemImage: "square.stack.3d.up"
                    )
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                }
            }

            Section("Date") {
                DatePicker(
                    "Care Date",
                    selection: $date,
                    in: ...Date.now,
                    displayedComponents: [.date, .hourAndMinute]
                )
            }
        }
        .navigationTitle("Log Care")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Cancel") {
                    dismiss()
                }
            }

            ToolbarItem(placement: .confirmationAction) {
                Button("Save", action: save)
            }
        }
    }

    private func save() {
        PlantRelationshipActions.logCare(type, for: plant, on: date, in: modelContext)
        dismiss()
    }
}
