import SwiftData
import SwiftUI

enum JoinPotMode {
    /// Move this plant into another plant's pot.
    case joinOtherPot
    /// Bring another plant into this plant's pot.
    case addToThisPot

    var navigationTitle: String {
        switch self {
        case .joinOtherPot: "Join Pot"
        case .addToThisPot: "Add to Pot"
        }
    }
}

struct JoinPotView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \Plant.name) private var plants: [Plant]

    let plant: Plant
    let mode: JoinPotMode

    init(plant: Plant, mode: JoinPotMode? = nil) {
        self.plant = plant
        self.mode = mode ?? (plant.sharesPot ? .addToThisPot : .joinOtherPot)
    }

    var body: some View {
        Group {
            if candidates.isEmpty {
                ContentUnavailableView {
                    Label("No Other Plants", systemImage: "leaf")
                } description: {
                    Text(emptyDescription)
                }
            } else {
                List(candidates) { other in
                    Button {
                        applyJoin(with: other)
                    } label: {
                        HStack(spacing: 14) {
                            PlantPhotoView(data: other.photoData, size: 48)

                            VStack(alignment: .leading, spacing: 4) {
                                Text(other.name)
                                    .font(.headline)
                                    .foregroundStyle(.primary)

                                Text(rowSubtitle(for: other))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }

                            Spacer(minLength: 8)

                            Image(systemName: "plus.circle.fill")
                                .foregroundStyle(.green)
                        }
                    }
                }
                .listStyle(.insetGrouped)
            }
        }
        .navigationTitle(mode.navigationTitle)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Cancel") {
                    dismiss()
                }
            }
        }
    }

    private var candidates: [Plant] {
        plants.filter { candidate in
            candidate.status == .active
                && candidate.persistentModelID != plant.persistentModelID
                && !plant.potMates.contains { $0.persistentModelID == candidate.persistentModelID }
        }
    }

    private var emptyDescription: String {
        switch mode {
        case .joinOtherPot:
            "Add another active plant first, then you can put them in the same pot."
        case .addToThisPot:
            "Every other active plant is already in this pot, or there are no other plants yet."
        }
    }

    private func rowSubtitle(for other: Plant) -> String {
        switch mode {
        case .joinOtherPot:
            if other.sharesPot {
                return "Join pot with \(other.potMates.map(\.name).joined(separator: ", "))"
            }
            return "Solo pot — \(plant.name) will join"
        case .addToThisPot:
            if other.sharesPot {
                return "Currently with \(other.potMates.map(\.name).joined(separator: ", "))"
            }
            return "Will move into \(plant.name)'s pot"
        }
    }

    private func applyJoin(with other: Plant) {
        switch mode {
        case .joinOtherPot:
            PlantRelationshipActions.join(plant, intoPotWith: other, in: modelContext)
        case .addToThisPot:
            PlantRelationshipActions.join(other, intoPotWith: plant, in: modelContext)
        }
        dismiss()
    }
}
