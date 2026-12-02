import SwiftData
import SwiftUI

enum AssociationLayout {
    static let tileSize: CGFloat = 56
    static let spacing: CGFloat = 18

    static func columns(forWidth width: CGFloat) -> Int {
        let stride = tileSize + spacing
        guard stride > 0 else { return 1 }
        return max(1, Int((width - spacing) / stride))
    }

    static func gridPoint(slot: Int, columns: Int) -> CGPoint {
        let safeColumns = max(1, columns)
        let column = slot % safeColumns
        let row = slot / safeColumns
        let stride = tileSize + spacing
        return CGPoint(
            x: spacing + tileSize / 2 + CGFloat(column) * stride,
            y: spacing + tileSize / 2 + CGFloat(row) * stride
        )
    }

    /// First grid slot that is not already occupied by another tile.
    static func nextOpenSlot(occupied: [CGPoint], columns: Int) -> CGPoint {
        let minimumDistance = tileSize * 0.85
        var slot = 0
        while slot < 10_000 {
            let point = gridPoint(slot: slot, columns: columns)
            let overlaps = occupied.contains { existing in
                hypot(existing.x - point.x, existing.y - point.y) < minimumDistance
            }
            if !overlaps {
                return point
            }
            slot += 1
        }
        return gridPoint(slot: occupied.count, columns: columns)
    }
}

struct PlantAssociationCanvas: View {
    let plants: [Plant]
    let location: PlantLocation

    @State private var pan: CGSize = .zero
    @State private var didCenter = false
    @State private var isLocked = true
    @GestureState private var panDrag: CGSize = .zero

    var body: some View {
        GeometryReader { geo in
            ZStack {
                Color(.systemGroupedBackground)
                    .contentShape(Rectangle())
                    .gesture(panGesture)

                ForEach(plants) { plant in
                    PlantAssociationDraggable(
                        plant: plant,
                        pan: effectivePan,
                        isLocked: isLocked,
                        onMoved: { point in
                            guard !isLocked else { return }
                            plant.associationX = clamped(point.x)
                            plant.associationY = clamped(point.y)
                            plant.associationZ = (plants.map(\.associationZ).max() ?? 0) + 1
                        },
                        onDelete: {
                            plant.moveToTrash()
                        }
                    )
                }
            }
            .coordinateSpace(name: "associationBoard")
            .clipped()
            .onAppear {
                updateLayout(for: geo.size, recenter: !didCenter)
            }
            .onChange(of: geo.size) { _, newSize in
                updateLayout(for: newSize, recenter: !didCenter)
            }
            .onChange(of: location) { _, _ in
                updateLayout(for: geo.size, recenter: true)
            }
            .onChange(of: plantIDs) { _, _ in
                updateLayout(for: geo.size, recenter: false)
            }
        }
        .overlay(alignment: .bottomTrailing) {
            Button {
                isLocked.toggle()
            } label: {
                Image(systemName: isLocked ? "lock.fill" : "lock.open.fill")
                    .font(.body.weight(.semibold))
                    .frame(width: 44, height: 44)
                    .background(.ultraThinMaterial, in: Circle())
            }
            .padding(16)
            .accessibilityLabel(isLocked ? "Unlock arrangement" : "Lock arrangement")
            .accessibilityValue(isLocked ? "Locked" : "Unlocked")
        }
        .accessibilityLabel("Visual association")
    }

    private var effectivePan: CGSize {
        CGSize(width: pan.width + panDrag.width, height: pan.height + panDrag.height)
    }

    private var plantIDs: [PersistentIdentifier] {
        plants.map(\.persistentModelID)
    }

    private var panGesture: some Gesture {
        DragGesture(coordinateSpace: .named("associationBoard"))
            .updating($panDrag) { value, state, _ in
                state = value.translation
            }
            .onEnded { value in
                pan.width += value.translation.width
                pan.height += value.translation.height
            }
    }

    private func updateLayout(for size: CGSize, recenter: Bool) {
        guard size.width > 1, size.height > 1 else { return }
        let placed = placeMissingTiles(in: size)
        if recenter || !didCenter {
            centerContent(in: size)
            didCenter = true
        } else if let newest = placed.last {
            reveal(newest, in: size)
        }
    }

    @discardableResult
    private func placeMissingTiles(in size: CGSize) -> [CGPoint] {
        var occupied = plants.compactMap(savedPosition(for:))
        let columns = AssociationLayout.columns(forWidth: size.width)
        var placed: [CGPoint] = []
        for plant in plants where savedPosition(for: plant) == nil {
            let point = AssociationLayout.nextOpenSlot(occupied: occupied, columns: columns)
            plant.associationX = point.x
            plant.associationY = point.y
            occupied.append(point)
            placed.append(point)
        }
        return placed
    }

    private func centerContent(in size: CGSize) {
        let points = plants.compactMap(savedPosition(for:))
        guard let minX = points.map(\.x).min(),
              let maxX = points.map(\.x).max(),
              let minY = points.map(\.y).min(),
              let maxY = points.map(\.y).max()
        else { return }

        let center = CGPoint(x: (minX + maxX) / 2, y: (minY + maxY) / 2)
        pan = CGSize(width: size.width / 2 - center.x, height: size.height / 2 - center.y)
    }

    private func reveal(_ point: CGPoint, in size: CGSize) {
        let screenX = point.x + pan.width
        let screenY = point.y + pan.height
        let margin = AssociationLayout.tileSize
        if screenX < margin {
            pan.width += margin - screenX
        } else if screenX > size.width - margin {
            pan.width += size.width - margin - screenX
        }
        if screenY < margin {
            pan.height += margin - screenY
        } else if screenY > size.height - margin {
            pan.height += size.height - margin - screenY
        }
    }

    private func savedPosition(for plant: Plant) -> CGPoint? {
        guard let x = plant.associationX, let y = plant.associationY else { return nil }
        return CGPoint(x: x, y: y)
    }

    private func clamped(_ value: CGFloat) -> Double {
        Double(min(max(value, -2_000), 4_000))
    }
}

private struct PlantAssociationDraggable: View {
    let plant: Plant
    let pan: CGSize
    let isLocked: Bool
    var onMoved: (CGPoint) -> Void
    var onDelete: () -> Void

    @GestureState private var translation: CGSize = .zero

    var body: some View {
        if isLocked {
            placed(tile)
        } else {
            placed(tile.highPriorityGesture(moveGesture))
        }
    }

    private var tile: some View {
        NavigationLink(value: plant) {
            PlantAssociationTile(plant: plant, isDragging: isDragging)
        }
        .buttonStyle(.plain)
        .frame(width: AssociationLayout.tileSize, height: AssociationLayout.tileSize)
        .contentShape(Rectangle())
    }

    private func placed<Content: View>(_ content: Content) -> some View {
        content
            .contextMenu {
                Button("Delete", systemImage: "trash", role: .destructive, action: onDelete)
            }
            .zIndex(translation != .zero ? 10_000 : Double(plant.associationZ))
            .position(displayedPosition)
    }

    private var isDragging: Bool {
        translation != .zero
    }

    private var displayedPosition: CGPoint {
        CGPoint(
            x: (plant.associationX ?? 0) + pan.width + translation.width,
            y: (plant.associationY ?? 0) + pan.height + translation.height
        )
    }

    private var moveGesture: some Gesture {
        DragGesture(minimumDistance: 8, coordinateSpace: .named("associationBoard"))
            .updating($translation) { value, state, _ in
                state = value.translation
            }
            .onEnded { value in
                onMoved(
                    CGPoint(
                        x: (plant.associationX ?? 0) + value.translation.width,
                        y: (plant.associationY ?? 0) + value.translation.height
                    )
                )
            }
    }
}

private struct PlantAssociationTile: View {
    let plant: Plant
    var isDragging: Bool

    var body: some View {
        ZStack(alignment: .bottom) {
            photo

            Text(daysText)
                .font(.subheadline.bold())
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .foregroundStyle(plant.isDueForWater ? Color.black.opacity(0.85) : Color.white)
                .padding(.horizontal, 6)
                .padding(.vertical, 3)
                .background(plant.isDueForWater ? Color.yellow : Color.black.opacity(0.55), in: Capsule())
                .padding(.bottom, 4)
        }
        .frame(width: AssociationLayout.tileSize, height: AssociationLayout.tileSize)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(Color.white.opacity(0.92), lineWidth: 2)
        }
        .shadow(color: .black.opacity(isDragging ? 0.28 : 0.16), radius: isDragging ? 8 : 3, y: isDragging ? 4 : 1)
        .scaleEffect(isDragging ? 1.08 : 1)
        .animation(.spring(duration: 0.2), value: isDragging)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityLabel)
    }

    private var photo: some View {
        Color.green.opacity(0.16)
            .overlay {
                if let data = plant.photoData, let image = UIImage(data: data) {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFill()
                } else {
                    Image(systemName: "leaf.fill")
                        .font(.body)
                        .foregroundStyle(.green.opacity(0.85))
                }
            }
            .clipped()
            .accessibilityHidden(true)
    }

    private var daysText: String {
        guard let days = plant.daysSinceWater else { return "—" }
        return "\(days)d"
    }

    private var accessibilityLabel: String {
        let watering: String
        if let days = plant.daysSinceWater {
            let since = "\(days) \(days == 1 ? "day" : "days") since watering"
            watering = plant.isDueForWater ? "\(since), due for water" : since
        } else {
            watering = "Not watered yet"
        }
        return "\(plant.name), \(watering). Drag to move."
    }
}
