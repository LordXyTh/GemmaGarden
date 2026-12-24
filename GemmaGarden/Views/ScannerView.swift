import SwiftUI

struct ScannerView: View {

    @State private var viewModel = ScannerViewModel()
    @State private var isCapturing = false
    @State private var showError = false

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ZStack {
            // MARK: - Camera Feed

            CameraPreviewView(cameraManager: viewModel.cameraManager)
                .ignoresSafeArea()

            // MARK: - Framing Guide

            if viewModel.capturedImage == nil {
                framingGuide
            }

            // MARK: - Top Bar

            VStack {
                topBar
                Spacer()
            }

            // MARK: - Bottom Bar

            VStack {
                Spacer()
                bottomBar
            }

            // MARK: - Processing Overlay

            if viewModel.capturedImage != nil && viewModel.analysisResult == nil {
                processingOverlay
            }

            // MARK: - Result Overlay

            if let result = viewModel.analysisResult, let image = viewModel.capturedImage {
                ResultOverlay(result: result, capturedImage: image, onRetake: {
                    viewModel.reset()
                }, onDone: {
                    dismiss()
                })
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(.easeInOut(duration: 0.35), value: viewModel.capturedImage != nil)
        .animation(.easeInOut(duration: 0.35), value: viewModel.analysisResult != nil)
        .onAppear { viewModel.startCamera() }
        .onDisappear { viewModel.stopCamera() }
        .onChange(of: viewModel.capturedImage) { _, newImage in
            if newImage != nil {
                Task { await viewModel.analyzeCapture() }
            }
        }
        .onChange(of: viewModel.errorMessage) { _, message in
            showError = message != nil
        }
        .alert(
            "Something Went Wrong",
            isPresented: $showError,
            presenting: viewModel.errorMessage
        ) { _ in
            Button("OK") { viewModel.errorMessage = nil }
        } message: { message in
            Text(message)
        }
    }

    // MARK: - Subviews

    private var framingGuide: some View {
        RoundedRectangle(cornerRadius: 16)
            .strokeBorder(
                Color.white.opacity(0.3),
                style: StrokeStyle(lineWidth: 2, dash: [8, 6])
            )
            .frame(
                width: UIScreen.main.bounds.width * 0.8,
                height: UIScreen.main.bounds.width * 0.8 * 1.2
            )
    }

    private var topBar: some View {
        HStack {
            Button {
                dismiss()
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 36, height: 36)
                    .background(.ultraThinMaterial, in: Circle())
            }

            Spacer()
        }
        .padding(.horizontal)
        .padding(.top, 8)
        .frame(maxWidth: .infinity)
        .background(
            LinearGradient(
                colors: [.black.opacity(0.5), .clear],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea(edges: .top)
        )
    }

    private var bottomBar: some View {
        VStack(spacing: 20) {
            Text("Center the plant in the frame")
                .font(.subheadline)
                .foregroundStyle(.white.opacity(0.7))

            captureButton
        }
        .padding(.bottom, 30)
        .frame(maxWidth: .infinity)
        .background(
            LinearGradient(
                colors: [.clear, .black.opacity(0.6)],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea(edges: .bottom)
        )
    }

    private var captureButton: some View {
        Button {
            viewModel.capturePhoto()
        } label: {
            ZStack {
                // Outer ring
                Circle()
                    .strokeBorder(.white, lineWidth: 4)
                    .frame(width: 72, height: 72)

                // Inner fill
                Circle()
                    .fill(.white)
                    .frame(width: 60, height: 60)
            }
        }
        .scaleEffect(isCapturing ? 0.85 : 1.0)
        .animation(.spring(duration: 0.15, bounce: 0.3), value: isCapturing)
        .simultaneousGesture(
            DragGesture(minimumDistance: 0)
                .onChanged { _ in isCapturing = true }
                .onEnded { _ in isCapturing = false }
        )
        .disabled(viewModel.capturedImage != nil)
        .opacity(viewModel.capturedImage != nil ? 0.4 : 1.0)
    }

    private var processingOverlay: some View {
        ZStack {
            Color.black.opacity(0.55)
                .ignoresSafeArea()

            VStack(spacing: 16) {
                ProgressView()
                    .tint(.white)
                    .scaleEffect(1.3)

                Text("Analyzing plant...")
                    .font(.headline)
                    .foregroundStyle(.white)
            }
        }
    }
}

// MARK: - Result Overlay (inline wrapper around the standalone ResultView)

/// Wraps the standalone `ResultView` with a "Scan Again" option for use
/// inside the ScannerView flow.
private struct ResultOverlay: View {
    let result: PlantAnalysisResult
    let capturedImage: UIImage
    let onRetake: () -> Void
    let onDone: () -> Void

    var body: some View {
        ZStack(alignment: .topLeading) {
            Color(.systemBackground)
                .ignoresSafeArea()

            VStack(spacing: 0) {
                ResultView(result: result, capturedImage: capturedImage)

                HStack(spacing: 12) {
                    Button {
                        onRetake()
                    } label: {
                        HStack {
                            Image(systemName: "camera.fill")
                            Text("Scan Again")
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                    }
                    .buttonStyle(.bordered)

                    Button {
                        onDone()
                    } label: {
                        HStack {
                            Image(systemName: "house.fill")
                            Text("Done")
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 14)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(.green)
                }
                .padding(.horizontal)
                .padding(.bottom, 20)
            }
        }
    }
}

#Preview {
    ScannerView()
}
