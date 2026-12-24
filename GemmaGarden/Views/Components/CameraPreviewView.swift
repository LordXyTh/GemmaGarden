import AVFoundation
import SwiftUI

/// Wraps an `AVCaptureVideoPreviewLayer` for use in SwiftUI.
struct CameraPreviewView: UIViewRepresentable {

    let cameraManager: CameraManager

    func makeUIView(context: Context) -> PreviewContainerView {
        let view = PreviewContainerView()
        view.previewLayer.session = cameraManager.session
        view.previewLayer.videoGravity = .resizeAspectFill
        return view
    }

    func updateUIView(_ uiView: PreviewContainerView, context: Context) {
        // Force a layout pass so the preview layer matches the current container size.
        uiView.setNeedsLayout()
    }
}

// MARK: - PreviewContainerView

/// A plain `UIView` whose layer is an `AVCaptureVideoPreviewLayer`, ensuring
/// the preview always fills the view's bounds automatically.
final class PreviewContainerView: UIView {

    override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }

    var previewLayer: AVCaptureVideoPreviewLayer {
        // swiftlint:disable:next force_cast
        layer as! AVCaptureVideoPreviewLayer
    }
}
