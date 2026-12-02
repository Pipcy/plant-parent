import SwiftData
import SwiftUI

@main
struct PlantParentApp: App {
    var sharedModelContainer: ModelContainer = {
        let schema = Schema([
            Plant.self,
            CareEvent.self,
            ProgressPhoto.self,
            PlantContainer.self
        ])

        do {
            return try ModelContainer(for: schema)
        } catch {
            fatalError("Could not create the model container: \(error)")
        }
    }()

    var body: some Scene {
        WindowGroup {
            RootView()
        }
        .modelContainer(sharedModelContainer)
    }
}

private struct RootView: View {
    @State private var showSplash = true

    var body: some View {
        ZStack {
            PlantListView()
                .opacity(showSplash ? 0 : 1)

            if showSplash {
                SplashView()
                    .transition(.opacity)
                    .zIndex(1)
            }
        }
        .task {
            try? await Task.sleep(for: .milliseconds(1400))
            withAnimation(.easeInOut(duration: 0.45)) {
                showSplash = false
            }
        }
    }
}
