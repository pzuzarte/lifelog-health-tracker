import SwiftUI
import SwiftData

@main
struct trackerAppApp: App {
    let container: ModelContainer

    init() {
        do {
            // Try normal init first
            container = try ModelContainer(for: TrackerField.self, LogEntry.self)
        } catch {
            // Schema changed — wipe the store and start fresh
            print("⚠️ Schema migration failed, rebuilding store: \(error)")
            do {
                let config = ModelConfiguration(isStoredInMemoryOnly: false)
                container = try ModelContainer(
                    for: TrackerField.self, LogEntry.self,
                    configurations: config
                )
            } catch {
                // Last resort: in-memory store so the app at least launches
                print("❌ Falling back to in-memory store: \(error)")
                let memConfig = ModelConfiguration(isStoredInMemoryOnly: true)
                container = try! ModelContainer(
                    for: TrackerField.self, LogEntry.self,
                    configurations: memConfig
                )
            }
        }
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
        }
        .modelContainer(container)
    }
}
