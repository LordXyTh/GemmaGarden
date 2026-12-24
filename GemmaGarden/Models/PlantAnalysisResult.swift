import Foundation

/// Matches the JSON schema that Gemma 4 is instructed to produce.
///
/// Expected model output format:
/// ```json
/// {
///   "plant_name": "Monstera Deliciosa",
///   "health_summary": "Healthy with minor yellowing on lower leaves.",
///   "care_steps": [
///     "Water when top 2 inches of soil are dry",
///     "Provide bright indirect light",
///     "Wipe leaves monthly to remove dust"
///   ]
/// }
/// ```
struct PlantAnalysisResult: Codable {
    let plantName: String
    let healthSummary: String
    let careSteps: [String]

    enum CodingKeys: String, CodingKey {
        case plantName = "plant_name"
        case healthSummary = "health_summary"
        case careSteps = "care_steps"
    }

    /// Derives a HealthStatus from the summary text using keyword matching.
    var inferredHealthStatus: HealthStatus {
        let lower = healthSummary.lowercased()
        if lower.contains("critical") || lower.contains("dying") || lower.contains("severe") {
            return .critical
        } else if lower.contains("attention") || lower.contains("yellow") || lower.contains("wilt") || lower.contains("issue") {
            return .needsAttention
        }
        return .healthy
    }
}
