import SwiftUI

struct PlantRowView: View {
    let plant: Plant

    var body: some View {
        HStack(spacing: 14) {
            PlantPhotoView(data: plant.photoData, size: 64)

            VStack(alignment: .leading, spacing: 5) {
                Text(plant.name)
                    .font(.headline)

                if !plant.species.isEmpty {
                    Text(plant.species)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }

                Text(ownedText)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)

                if plant.sharesPot {
                    Label(
                        "With \(plant.potMates.map(\.name).joined(separator: ", "))",
                        systemImage: "square.stack.3d.up"
                    )
                    .font(.caption)
                    .foregroundStyle(.secondary)
                } else if plant.origin == .cutting || plant.origin == .division {
                    Label(plant.origin.title, systemImage: "scissors")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.vertical, 4)

            Spacer(minLength: 8)

            if plant.location == .outdoor {
                outdoorWateringStatus
            } else {
                indoorWateringStatus
            }
        }
    }

    private var indoorWateringStatus: some View {
        VStack(spacing: 1) {
            HStack(spacing: 4) {
                Image(systemName: "drop.fill")
                    .font(.caption)
                    .foregroundStyle(wateringColor)

                Text(daysSinceWater.map(String.init) ?? "—")
                    .font(.title.bold())
                    .foregroundStyle(wateringColor)
            }

            Text(daysSinceWaterLabel)
                .font(.caption2)
                .foregroundStyle(plant.isDueForWater ? wateringColor : .secondary)
                .multilineTextAlignment(.center)
        }
        .frame(minWidth: 72)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(wateringAccessibilityLabel)
    }

    private var outdoorWateringStatus: some View {
        VStack(alignment: .trailing, spacing: 2) {
            HStack(spacing: 4) {
                Image(systemName: "drop")
                    .font(.caption2)
                Text(outdoorWateringText)
                    .font(.caption)
            }
            .foregroundStyle(plant.isDueForWater ? wateringColor : .secondary)
        }
        .frame(minWidth: 72, alignment: .trailing)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(wateringAccessibilityLabel)
    }

    private var ownedText: String {
        let days = plant.daysOwned
        return "Owned for \(days) \(days == 1 ? "day" : "days")"
    }

    private var daysSinceWater: Int? {
        plant.daysSinceWater
    }

    private var wateringColor: Color {
        plant.isDueForWater ? .yellow : .blue
    }

    private var daysSinceWaterLabel: String {
        guard let daysSinceWater else {
            return "not watered"
        }
        return daysSinceWater == 1 ? "day since water" : "days since water"
    }

    private var outdoorWateringText: String {
        guard let daysSinceWater else {
            return "Not watered"
        }
        if daysSinceWater == 0 {
            return "Watered today"
        }
        return "Watered \(daysSinceWater)d ago"
    }

    private var wateringAccessibilityLabel: String {
        guard let daysSinceWater else {
            return "Not watered yet"
        }
        let status = "\(daysSinceWater) \(daysSinceWater == 1 ? "day" : "days") since watering"
        return plant.isDueForWater ? "\(status), due for water" : status
    }
}

struct PlantBentoTile: View {
    let plant: Plant
    var onWater: () -> Void

    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            NavigationLink(value: plant) {
                ZStack(alignment: .bottomLeading) {
                    photo

                    if hasPhoto {
                        LinearGradient(
                            colors: [.clear, .black.opacity(0.62)],
                            startPoint: .center,
                            endPoint: .bottom
                        )
                    }

                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 4) {
                            Text(plant.name)
                                .font(.subheadline.bold())
                                .lineLimit(1)

                            if plant.sharesPot {
                                Image(systemName: "square.stack.3d.up")
                                    .font(.caption2)
                                    .accessibilityLabel("Shares a pot")
                            }
                        }

                        Text(subtitle)
                            .font(.caption2)
                            .lineLimit(1)
                            .foregroundStyle(hasPhoto ? AnyShapeStyle(.white.opacity(0.85)) : AnyShapeStyle(.secondary))
                    }
                    .foregroundStyle(hasPhoto ? AnyShapeStyle(.white) : AnyShapeStyle(.primary))
                    .padding(10)
                    .padding(.trailing, 44)
                    .frame(maxWidth: .infinity, alignment: .leading)

                    waterBadge
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                        .padding(8)
                }
                .frame(maxWidth: .infinity)
                .aspectRatio(1, contentMode: .fit)
                .background(hasPhoto ? Color.black : Color.green.opacity(0.14))
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            }
            .buttonStyle(.plain)
            .accessibilityLabel(accessibilityLabel)

            Button(action: onWater) {
                Image(systemName: "drop.fill")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white)
                    .frame(width: 34, height: 34)
                    .background(Color.blue, in: Circle())
                    .shadow(color: .black.opacity(0.2), radius: 3, y: 1)
            }
            .buttonStyle(.borderless)
            .padding(10)
            .accessibilityLabel("Water \(plant.name)")
        }
    }

    private var photo: some View {
        Color.clear
            .overlay {
                if let image = plantImage {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                } else {
                    Image(systemName: "leaf.fill")
                        .font(.title2)
                        .foregroundStyle(.green.opacity(0.8))
                }
            }
            .clipped()
            .accessibilityHidden(true)
    }

    private var waterBadge: some View {
        HStack(spacing: 3) {
            Image(systemName: plant.location == .outdoor ? "drop" : "drop.fill")
            Text(waterShortText)
        }
        .font(.caption2.bold())
        .foregroundStyle(plant.isDueForWater ? Color.black.opacity(0.85) : Color.primary)
        .padding(.horizontal, 7)
        .padding(.vertical, 4)
        .background {
            Capsule()
                .fill(plant.isDueForWater ? AnyShapeStyle(.yellow) : AnyShapeStyle(.ultraThinMaterial))
        }
        .accessibilityHidden(true)
    }

    private var plantImage: UIImage? {
        guard let data = plant.photoData else { return nil }
        return UIImage(data: data)
    }

    private var hasPhoto: Bool {
        plantImage != nil
    }

    private var subtitle: String {
        plant.species.isEmpty ? ownedText : plant.species
    }

    private var ownedText: String {
        let days = plant.daysOwned
        return "Owned \(days) \(days == 1 ? "day" : "days")"
    }

    private var waterShortText: String {
        guard let days = plant.daysSinceWater else { return "None" }
        if days == 0 { return "Today" }
        return "\(days)d"
    }

    private var accessibilityLabel: String {
        var parts = [plant.name]
        if !plant.species.isEmpty {
            parts.append(plant.species)
        }
        parts.append(ownedText)
        if plant.sharesPot {
            parts.append("Shares a pot with \(plant.potMates.map(\.name).joined(separator: ", "))")
        }
        if let days = plant.daysSinceWater {
            let since = "\(days) \(days == 1 ? "day" : "days") since watering"
            parts.append(plant.isDueForWater ? "\(since), due for water" : since)
        } else {
            parts.append("Not watered yet")
        }
        return parts.joined(separator: ", ")
    }
}
