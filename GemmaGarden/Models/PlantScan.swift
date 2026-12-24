import Foundation
import SwiftData

/// Represents the health assessment outcome from Gemma analysis.
enum HealthStatus: String, Codable, CaseIterable {
    case healthy
    case needsAttention
    case critical

    var label: String {
        switch self {
        case .healthy: "Healthy"
        case .needsAttention: "Needs Attention"
        case .critical: "Critical"
        }
    }

    var emoji: String {
        switch self {
        case .healthy: "leaf.fill"        // SF Symbol
        case .needsAttention: "exclamationmark.triangle.fill"
        case .critical: "xmark.octagon.fill"
        }
    }
}

/// A persisted record of a single plant health scan.
@Model
final class PlantScan {
    var id: UUID
    var timestamp: Date
    @Attribute(.externalStorage) var imageData: Data
    var plantName: String
    var healthStatus: HealthStatus
    var analysisText: String
    var careSteps: [String]

    init(
        imageData: Data,
        plantName: String,
        healthStatus: HealthStatus,
        analysisText: String,
        careSteps: [String]
    ) {
        self.id = UUID()
        self.timestamp = Date()
        self.imageData = imageData
        self.plantName = plantName
        self.healthStatus = healthStatus
        self.analysisText = analysisText
        self.careSteps = careSteps
    }
}
