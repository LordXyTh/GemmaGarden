import Foundation
import Combine
import UIKit

/// Drives the plant-scanning flow: camera control, photo capture, and AI analysis.
@Observable
final class ScannerViewModel {

    let cameraManager = CameraManager()

    var capturedImage: UIImage?
    var isProcessing = false
    var analysisResult: PlantAnalysisResult?
    var errorMessage: String?

    private var cancellables = Set<AnyCancellable>()

    init() {
        observeCameraCapture()
    }

    // MARK: - Camera

    func startCamera() {
        cameraManager.requestPermission { [weak self] granted in
            if granted {
                self?.cameraManager.startSession()
            }
        }
    }

    func stopCamera() {
        cameraManager.stopSession()
    }

    func capturePhoto() {
        #if targetEnvironment(simulator)
        // Simulator can't capture real photos — use a placeholder so the full flow works.
        let size = CGSize(width: 512, height: 512)
        let renderer = UIGraphicsImageRenderer(size: size)
        let placeholder = renderer.image { ctx in
            UIColor.systemGreen.withAlphaComponent(0.3).setFill()
            ctx.fill(CGRect(origin: .zero, size: size))
            let text = "Simulator\nPlant Photo" as NSString
            let attrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 36, weight: .bold),
                .foregroundColor: UIColor.darkGray
            ]
            text.draw(at: CGPoint(x: 120, y: 220), withAttributes: attrs)
        }
        capturedImage = placeholder
        #else
        cameraManager.capturePhoto()
        #endif
    }

    // MARK: - Analysis

    /// Sends the captured image to the on-device Gemma model for analysis.
    func analyzeCapture() async {
        guard let image = capturedImage else { return }

        isProcessing = true
        errorMessage = nil

        do {
            let result = try await PlantInferenceService.shared.analyzePlant(image: image)
            analysisResult = result
        } catch {
            errorMessage = error.localizedDescription
        }

        isProcessing = false
    }

    /// Clears all capture/analysis state and restarts the camera session.
    func reset() {
        capturedImage = nil
        analysisResult = nil
        errorMessage = nil
        startCamera()
    }

    // MARK: - Observation

    /// Watches `cameraManager.capturedImage` via Combine and bridges it into
    /// the view model's own `capturedImage` property.
    private func observeCameraCapture() {
        cameraManager.$capturedImage
            .compactMap { $0 }
            .receive(on: DispatchQueue.main)
            .sink { [weak self] image in
                self?.capturedImage = image
            }
            .store(in: &cancellables)
    }
}
