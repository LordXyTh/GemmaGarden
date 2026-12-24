import SwiftUI

/// A loading screen shown while Gemma 4 analyzes the captured plant image.
struct ProcessingView: View {

    let capturedImage: UIImage

    @State private var pulseOpacity: Double = 1.0
    @State private var rotationAngle: Double = 0.0

    var body: some View {
        ZStack {
            // Blurred background from the captured photo
            Image(uiImage: capturedImage)
                .resizable()
                .aspectRatio(contentMode: .fill)
                .blur(radius: 20)
                .ignoresSafeArea()

            // Dark overlay for contrast
            Color.black.opacity(0.4)
                .ignoresSafeArea()

            // Centered content
            VStack(spacing: 28) {
                ProgressView()
                    .progressViewStyle(.circular)
                    .tint(.white)
                    .scaleEffect(1.4)

                Text("Gemma 4 is analyzing your plant...")
                    .font(.title3.weight(.medium))
                    .foregroundStyle(.white)
                    .multilineTextAlignment(.center)
                    .opacity(pulseOpacity)
                    .animation(
                        .easeInOut(duration: 1.2).repeatForever(autoreverses: true),
                        value: pulseOpacity
                    )

                Image(systemName: "sparkles")
                    .font(.system(size: 32, weight: .medium))
                    .foregroundStyle(.white.opacity(0.85))
                    .rotationEffect(.degrees(rotationAngle))
                    .animation(
                        .linear(duration: 3.0).repeatForever(autoreverses: false),
                        value: rotationAngle
                    )
            }
            .padding(40)
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        }
        .onAppear {
            pulseOpacity = 0.4
            rotationAngle = 360
        }
    }
}

#Preview {
    ProcessingView(capturedImage: UIImage(systemName: "leaf.fill")!)
}
