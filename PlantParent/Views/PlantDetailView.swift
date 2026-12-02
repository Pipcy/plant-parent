import SwiftData
import SwiftUI

struct PlantDetailView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(\.colorScheme) private var colorScheme
    @Bindable var plant: Plant

    @State private var isEditing = false
    @State private var isLoggingCare = false
    @State private var isAddingProgressPhoto = false
    @State private var isPropagating = false
    @State private var isJoiningPot = false
    @State private var logType: CareEventType = .water
    @State private var isConfirmingDelete = false
    @State private var isConfirmingSeparate = false
    @State private var isShowingArchiveOptions = false

    var body: some View {
        List {
            Section {
                VStack(spacing: 14) {
                    PlantPhotoView(data: plant.photoData, size: 180)

                    VStack(spacing: 4) {
                        Text(plant.name)
                            .font(.title2.bold())
                        if !plant.species.isEmpty {
                            Text(plant.species)
                                .foregroundStyle(.secondary)
                        }
                        if !plant.scientificName.isEmpty,
                           plant.scientificName != plant.species {
                            Text(plant.scientificName)
                                .font(.subheadline)
                                .italic()
                                .foregroundStyle(.secondary)
                        }
                        Text(ownedText)
                            .foregroundStyle(.secondary)
                        if plant.origin != .purchased {
                            Text(plant.origin.title)
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.secondary)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 4)
                                .background(.quaternary, in: Capsule())
                                .padding(.top, 2)
                        }
                        if !plant.isActive {
                            Text(plant.status.title)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(.secondary)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 4)
                                .background(.quaternary, in: Capsule())
                                .padding(.top, 4)
                        }
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 12)
                .listRowBackground(Color.clear)
            }

            if showsRelationships {
                Section("Relationships") {
                    if let parent = plant.parentPlant {
                        labeledPlantLink(
                            title: "Propagated from",
                            plant: parent
                        )
                    }

                    if plant.sharesPot {
                        ForEach(plant.potMates) { mate in
                            labeledPlantLink(
                                title: "Shares pot with",
                                plant: mate
                            )
                        }
                    }

                    let activeOffspring = plant.offspring
                        .filter(\.isActive)
                        .sorted {
                            $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending
                        }
                    ForEach(activeOffspring) { child in
                        labeledPlantLink(
                            title: child.origin == .division ? "Division" : "Cutting",
                            plant: child
                        )
                    }
                }
            }

            if plant.isActive {
                Section("Pot & Propagation") {
                    Button {
                        isPropagating = true
                    } label: {
                        Label("Propagate Cutting…", systemImage: "scissors")
                    }

                    Button {
                        isJoiningPot = true
                    } label: {
                        Label(
                            plant.sharesPot ? "Add Plant to This Pot…" : "Join Another Pot…",
                            systemImage: "square.stack.3d.up"
                        )
                    }

                    if plant.sharesPot {
                        Button(role: .destructive) {
                            isConfirmingSeparate = true
                        } label: {
                            Label("Separate from Pot", systemImage: "arrow.triangle.branch")
                        }
                    }
                }
            }

            Section("Care") {
                if plant.sharesPot {
                    Text("Water and feed apply to everyone in this pot.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }

                VStack(spacing: 12) {
                    careButton(for: .water, color: .blue)

                    HStack(spacing: 12) {
                        careButton(for: .fertilize, color: .green)
                        careButton(for: .repot, color: .orange)
                    }
                }
                .listRowInsets(EdgeInsets(top: 12, leading: 16, bottom: 12, trailing: 16))

                careSummary(for: .water)
                careSummary(for: .fertilize)
                careSummary(for: .repot)

                Button {
                    logType = .water
                    isLoggingCare = true
                } label: {
                    Label("Log a Different Date", systemImage: "calendar.badge.plus")
                }
            }

            Section("Care Instruction") {
                TextEditor(text: $plant.careInstructions)
                    .frame(minHeight: 110)
                    .overlay(alignment: .topLeading) {
                        if plant.careInstructions.isEmpty {
                            Text("Add care instructions…")
                                .foregroundStyle(.tertiary)
                                .padding(.top, 8)
                                .padding(.leading, 5)
                                .allowsHitTesting(false)
                        }
                    }
                    .accessibilityLabel("Care instructions")
            }

            Section("Progress Photos") {
                if plant.progressPhotos.isEmpty {
                    ContentUnavailableView {
                        Label("No Progress Photos", systemImage: "camera")
                    } description: {
                        Text("Take dated photos to follow \(plant.name)'s growth.")
                    }
                } else {
                    ProgressPhotoGalleryView(photos: plant.progressPhotos)
                }

                Button {
                    isAddingProgressPhoto = true
                } label: {
                    Label("Add Progress Photo", systemImage: "camera.fill")
                }
            }

            if !plant.plantNotes.isEmpty {
                Section("Notes") {
                    Text(plant.plantNotes)
                }
            }

            Section("Care History") {
                if sortedEvents.isEmpty {
                    Text("No care logged yet.")
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(sortedEvents) { event in
                        CareEventRow(event: event)
                            .swipeActions {
                                Button("Delete", role: .destructive) {
                                    modelContext.delete(event)
                                }
                            }
                    }
                }
            }

            Section("Plant Details") {
                LabeledContent("Location") {
                    HStack(spacing: 6) {
                        Image(systemName: plant.location.systemImage)
                        Text(plant.location.title)
                    }
                    .foregroundStyle(.secondary)
                }

                LabeledContent("Origin") {
                    Text(plant.origin.title)
                }

                if !plant.isActive {
                    LabeledContent("Status") {
                        Text(plant.status.title)
                    }

                    if let statusChangedOn = plant.statusChangedOn {
                        LabeledContent(plant.isDeleted ? "Deleted On" : "Archived On") {
                            Text(
                                statusChangedOn,
                                format: .dateTime.month(.abbreviated).day().year()
                            )
                        }
                    }
                }

                LabeledContent("Date Acquired") {
                    Text(plant.acquiredOn, format: .dateTime.month(.abbreviated).day().year())
                }

                if let propagatedOn = plant.propagatedOn {
                    LabeledContent(plant.origin == .division ? "Divided On" : "Propagated On") {
                        Text(
                            propagatedOn,
                            format: .dateTime.month(.abbreviated).day().year()
                        )
                    }
                }

                if let purchasePrice = plant.purchasePrice {
                    LabeledContent("Purchase Price") {
                        Text(
                            purchasePrice,
                            format: .currency(code: currencyCode)
                        )
                    }
                }
            }

            Section {
                if plant.isActive {
                    Button("Move to Archive…") {
                        isShowingArchiveOptions = true
                    }

                    Button("Delete Plant", role: .destructive) {
                        isConfirmingDelete = true
                    }
                } else if plant.isDeleted {
                    Button("Restore to Collection") {
                        plant.restoreToCollection()
                        dismiss()
                    }

                    Button("Delete Forever", role: .destructive) {
                        isConfirmingDelete = true
                    }
                } else {
                    Button("Restore to Collection") {
                        plant.restoreToCollection()
                        dismiss()
                    }

                    Picker(
                        "Location",
                        selection: Binding(
                            get: { plant.location },
                            set: { plant.location = $0 }
                        )
                    ) {
                        ForEach(PlantLocation.allCases) { location in
                            Text(location.title).tag(location)
                        }
                    }

                    Button("Delete Plant", role: .destructive) {
                        isConfirmingDelete = true
                    }
                }
            }
        }
        .navigationTitle(plant.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button("Edit") {
                    isEditing = true
                }
            }
        }
        .sheet(isPresented: $isEditing) {
            NavigationStack {
                PlantFormView(plant: plant)
            }
        }
        .sheet(isPresented: $isLoggingCare) {
            NavigationStack {
                CareLogView(plant: plant, initialType: logType)
            }
        }
        .sheet(isPresented: $isAddingProgressPhoto) {
            NavigationStack {
                ProgressPhotoFormView(plant: plant)
            }
        }
        .sheet(isPresented: $isPropagating) {
            NavigationStack {
                PropagatePlantView(source: plant)
            }
        }
        .sheet(isPresented: $isJoiningPot) {
            NavigationStack {
                JoinPotView(plant: plant)
            }
        }
        .confirmationDialog(
            plant.isDeleted ? "Delete \(plant.name) forever?" : "Delete \(plant.name)?",
            isPresented: $isConfirmingDelete,
            titleVisibility: .visible
        ) {
            if plant.isDeleted {
                Button("Delete Forever", role: .destructive) {
                    let container = plant.container
                    modelContext.delete(plant)
                    if let container {
                        PlantRelationshipActions.cleanupIfEmpty(container, in: modelContext)
                    }
                    dismiss()
                }
            } else {
                Button("Move to Recently Deleted", role: .destructive) {
                    plant.moveToTrash()
                    dismiss()
                }
            }
        } message: {
            if plant.isDeleted {
                Text("This also deletes all of its care history and progress photos. This cannot be undone.")
            } else {
                Text("The plant moves to Recently Deleted in Archive. You can restore it later.")
            }
        }
        .confirmationDialog(
            "Separate \(plant.name) from pot?",
            isPresented: $isConfirmingSeparate,
            titleVisibility: .visible
        ) {
            Button("Separate") {
                PlantRelationshipActions.separate(plant, in: modelContext)
            }
        } message: {
            Text("This plant will get its own care schedule. Timeline and photos stay with it.")
        }
        .confirmationDialog(
            "Move \(plant.name) to Archive",
            isPresented: $isShowingArchiveOptions,
            titleVisibility: .visible
        ) {
            ForEach(PlantStatus.archiveCases) { status in
                Button(status.title) {
                    plant.archive(as: status)
                    dismiss()
                }
            }
        } message: {
            Text("Choose why this plant is leaving your active collection. You can restore it later from Archive.")
        }
    }

    private var showsRelationships: Bool {
        plant.parentPlant != nil
            || plant.sharesPot
            || plant.offspring.contains(where: \.isActive)
    }

    private var sortedEvents: [CareEvent] {
        plant.careEvents.sorted { $0.date > $1.date }
    }

    private var ownedText: String {
        let days = plant.daysOwned
        return "Owned for \(days) \(days == 1 ? "day" : "days")"
    }

    private var currencyCode: String {
        Locale.current.currency?.identifier ?? "USD"
    }

    private func labeledPlantLink(title: String, plant related: Plant) -> some View {
        NavigationLink {
            PlantDetailView(plant: related)
        } label: {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text(related.name)
                    .foregroundStyle(.primary)
            }
        }
    }

    private func careButton(for type: CareEventType, color: Color) -> some View {
        Button {
            log(type, on: .now)
        } label: {
            HStack {
                Image(systemName: type.systemImage)
                    .foregroundStyle(color)
                Text(type.title)
                    .foregroundStyle(.white)
            }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
        }
        .buttonStyle(.borderedProminent)
        .tint(careButtonBackground)
        .accessibilityHint(
            type.isSharedCare && plant.sharesPot
                ? "Logs this care for today for everyone in the pot"
                : "Logs this care action for today"
        )
    }

    private var careButtonBackground: Color {
        if colorScheme == .dark {
            Color(red: 0.13, green: 0.25, blue: 0.17)
        } else {
            Color(red: 0.39, green: 0.51, blue: 0.37)
        }
    }

    private func careSummary(for type: CareEventType) -> some View {
        HStack {
            Label(type.pastTenseTitle, systemImage: type.systemImage)
            Spacer()
            if let date = plant.latestEvent(of: type)?.date {
                Text(daysAgoText(from: date))
                    .foregroundStyle(.secondary)
            } else {
                Text("Never")
                    .foregroundStyle(.secondary)
            }
        }
    }

    private func daysAgoText(from date: Date, calendar: Calendar = .current) -> String {
        let start = calendar.startOfDay(for: date)
        let end = calendar.startOfDay(for: .now)
        let days = max(0, calendar.dateComponents([.day], from: start, to: end).day ?? 0)

        switch days {
        case 0: return "Today"
        case 1: return "1 day ago"
        default: return "\(days) days ago"
        }
    }

    private func log(_ type: CareEventType, on date: Date) {
        PlantRelationshipActions.logCare(type, for: plant, on: date, in: modelContext)
    }
}

private struct CareEventRow: View {
    let event: CareEvent

    var body: some View {
        Label {
            VStack(alignment: .leading, spacing: 2) {
                HStack {
                    Text(event.type.pastTenseTitle)
                    Spacer()
                    Text(event.date, format: .dateTime.month(.abbreviated).day().year())
                        .foregroundStyle(.secondary)
                }
                if !event.notes.isEmpty {
                    Text(event.notes)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        } icon: {
            Image(systemName: event.type.systemImage)
                .foregroundStyle(eventColor)
        }
    }

    private var eventColor: Color {
        switch event.type {
        case .water: .blue
        case .fertilize: .green
        case .repot: .orange
        case .propagate: .purple
        case .separate: .indigo
        case .join: .teal
        }
    }
}
