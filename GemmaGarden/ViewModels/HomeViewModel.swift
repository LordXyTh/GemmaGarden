import Foundation
import SwiftData

/// Orchestrates actions on the Home screen.
///
/// Note: Plant scan data is loaded via `@Query` directly in the SwiftUI view,
/// which is the idiomatic SwiftData pattern. This view model only handles
/// mutations that require a `ModelContext`.
@Observable
final class HomeViewModel {

    /// Deletes a scan from SwiftData.
    func deleteScan(_ scan: PlantScan, from context: ModelContext) {
        context.delete(scan)
    }
}
