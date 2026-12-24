import Foundation
import SwiftData
import UIKit

/// Holds an analysis result and its source image, and handles persisting to SwiftData.
@Observable
final class ResultViewModel {

    let result: PlantAnalysisResult
    let capturedImage: UIImage
    var isSaved = false

    init(result: PlantAnalysisResult, capturedImage: UIImage) {
        self.result = result
        self.capturedImage = capturedImage
    }

    /// Creates a `PlantScan` from the analysis result and inserts it into SwiftData.
    func saveToGardenLog(context: ModelContext) {
        guard let imageData = capturedImage.jpegData(compressionQuality: 0.7) else { return }

        let scan = PlantScan(
            imageData: imageData,
            plantName: result.plantName,
            healthStatus: result.inferredHealthStatus,
            analysisText: result.healthSummary,
            careSteps: result.careSteps
        )

        context.insert(scan)
        isSaved = true
    }
}
