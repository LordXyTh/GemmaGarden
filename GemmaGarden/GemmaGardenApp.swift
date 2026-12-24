import SwiftUI
import SwiftData

@main
struct GemmaGardenApp: App {
    var body: some Scene {
        WindowGroup {
            HomeView()
        }
        .modelContainer(for: PlantScan.self)
    }
}
