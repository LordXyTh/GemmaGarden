import AVFoundation
import Combine
import SwiftUI

// MARK: - CameraError

enum CameraError: Error, LocalizedError {
    case accessDenied
    case configurationFailed
    case captureFailed

    var errorDescription: String? {
        switch self {
        case .accessDenied:
            return "Camera access has been denied. Please enable it in Settings."
        case .configurationFailed:
            return "Failed to configure the camera session."
        case .captureFailed:
            return "Failed to capture a photo."
        }
    }
}

// MARK: - CameraManager

final class CameraManager: NSObject, ObservableObject {

    // MARK: Published Properties

    @Published var isAuthorized = false
    @Published var capturedImage: UIImage?
    @Published var isSessionRunning = false
    @Published var error: CameraError?

    // MARK: Private Properties

    let session = AVCaptureSession()
    private let photoOutput = AVCapturePhotoOutput()
    private let sessionQueue = DispatchQueue(label: "camera.session")
    private var isConfigured = false

    // MARK: - Permission

    func requestPermission(completion: @escaping (Bool) -> Void = { _ in }) {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized:
            DispatchQueue.main.async {
                self.isAuthorized = true
                completion(true)
            }
        case .notDetermined:
            AVCaptureDevice.requestAccess(for: .video) { [weak self] granted in
                DispatchQueue.main.async {
                    self?.isAuthorized = granted
                    if !granted {
                        self?.error = .accessDenied
                    }
                    completion(granted)
                }
            }
        default:
            DispatchQueue.main.async {
                self.isAuthorized = false
                self.error = .accessDenied
                completion(false)
            }
        }
    }

    // MARK: - Session Management

    func startSession() {
        sessionQueue.async { [weak self] in
            guard let self else { return }

            guard self.isAuthorized else {
                DispatchQueue.main.async { self.error = .accessDenied }
                return
            }

            if !self.isConfigured {
                self.configureSession()
            }

            guard self.isConfigured else { return }

            if !self.session.isRunning {
                self.session.startRunning()
                DispatchQueue.main.async { self.isSessionRunning = true }
            }
        }
    }

    func stopSession() {
        sessionQueue.async { [weak self] in
            guard let self else { return }

            if self.session.isRunning {
                self.session.stopRunning()
                DispatchQueue.main.async { self.isSessionRunning = false }
            }
        }
    }

    // MARK: - Photo Capture

    func capturePhoto() {
        sessionQueue.async { [weak self] in
            guard let self else { return }

            guard self.session.isRunning else {
                DispatchQueue.main.async { self.error = .captureFailed }
                return
            }

            let settings = AVCapturePhotoSettings()
            settings.photoQualityPrioritization = .quality
            self.photoOutput.capturePhoto(with: settings, delegate: self)
        }
    }

    // MARK: - Private Configuration

    private func configureSession() {
        session.beginConfiguration()
        defer { session.commitConfiguration() }

        session.sessionPreset = .photo

        // Add video input
        guard
            let camera = AVCaptureDevice.default(
                .builtInWideAngleCamera, for: .video, position: .back
            ),
            let input = try? AVCaptureDeviceInput(device: camera),
            session.canAddInput(input)
        else {
            DispatchQueue.main.async { self.error = .configurationFailed }
            return
        }
        session.addInput(input)

        // Add photo output
        guard session.canAddOutput(photoOutput) else {
            DispatchQueue.main.async { self.error = .configurationFailed }
            return
        }
        session.addOutput(photoOutput)
        photoOutput.maxPhotoQualityPrioritization = .quality

        isConfigured = true
    }
}

// MARK: - AVCapturePhotoCaptureDelegate

extension CameraManager: AVCapturePhotoCaptureDelegate {

    func photoOutput(
        _ output: AVCapturePhotoOutput,
        didFinishProcessingPhoto photo: AVCapturePhoto,
        error: Error?
    ) {
        if error != nil {
            DispatchQueue.main.async { self.error = .captureFailed }
            return
        }

        guard
            let data = photo.fileDataRepresentation(),
            let image = UIImage(data: data)
        else {
            DispatchQueue.main.async { self.error = .captureFailed }
            return
        }

        let resized = image.resized(maxDimension: 384)

        DispatchQueue.main.async {
            self.capturedImage = resized
        }
    }
}

// MARK: - UIImage Resizing

private extension UIImage {

    func resized(maxDimension: CGFloat) -> UIImage {
        let currentMax = max(size.width, size.height)

        guard currentMax > maxDimension else { return self }

        let scale = maxDimension / currentMax
        let newSize = CGSize(
            width: size.width * scale,
            height: size.height * scale
        )

        let renderer = UIGraphicsImageRenderer(size: newSize)
        return renderer.image { _ in
            draw(in: CGRect(origin: .zero, size: newSize))
        }
    }
}
