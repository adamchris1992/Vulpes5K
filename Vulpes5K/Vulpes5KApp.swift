import SwiftData
import SwiftUI

@main
struct Vulpes5KApp: App {
    let modelContainer: ModelContainer

    init() {
        let isRunningTests = ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil
        let config = ModelConfiguration(isStoredInMemoryOnly: isRunningTests)
        do {
            modelContainer = try ModelContainer(for: UserSettings.self, WorkoutSession.self, configurations: config)
        } catch {
            fatalError("Failed to initialize SwiftData ModelContainer: \(error)")
        }
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
        }
        .modelContainer(modelContainer)
    }
}
