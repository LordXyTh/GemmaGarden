import SwiftUI
import SwiftData

/// Displays the Gemma 4 analysis results in a card-based layout.
struct ResultView: View {

    @State private var viewModel: ResultViewModel
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    @State private var showRawAnalysis = false

    init(result: PlantAnalysisResult, capturedImage: UIImage) {
        _viewModel = State(initialValue: ResultViewModel(result: result, capturedImage: capturedImage))
    }

    // MARK: - Derived helpers

    private var healthStatus: HealthStatus {
        viewModel.result.inferredHealthStatus
    }

    private var healthGradient: LinearGradient {
        switch healthStatus {
        case .healthy:
            LinearGradient(colors: [.green, .green.opacity(0.75)], startPoint: .topLeading, endPoint: .bottomTrailing)
        case .needsAttention:
            LinearGradient(colors: [.orange, .orange.opacity(0.75)], startPoint: .topLeading, endPoint: .bottomTrailing)
        case .critical:
            LinearGradient(colors: [.red, .red.opacity(0.75)], startPoint: .topLeading, endPoint: .bottomTrailing)
        }
    }

    // MARK: - Body

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                if PlantInferenceService.shared.isDemoMode { demoBanner }
                heroImage
                plantName
                healthCard
                careCard
                rawAnalysisSection
                saveButton
            }
            .padding()
        }
        .background(Color(.systemGroupedBackground))
        .navigationBarTitleDisplayMode(.inline)
    }

    // MARK: - Demo Banner

    private var demoBanner: some View {
        Label("Demo mode: this is sample data, not an analysis of your photo. Add the model files to scan for real.", systemImage: "info.circle.fill")
            .font(.footnote.weight(.semibold))
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding()
            .background(.yellow.opacity(0.25), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    // MARK: - Hero Image

    private var heroImage: some View {
        Image(uiImage: viewModel.capturedImage)
            .resizable()
            .aspectRatio(contentMode: .fill)
            .frame(height: 260)
            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
            .shadow(color: .black.opacity(0.15), radius: 12, x: 0, y: 6)
    }

    // MARK: - Plant Name

    private var plantName: some View {
        Text(viewModel.result.plantName)
            .font(.largeTitle.weight(.bold))
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: - Health Status Card

    private var healthCard: some View {
        HStack(spacing: 12) {
            Image(systemName: healthStatus.emoji)
                .font(.title2)
                .foregroundStyle(.white)

            VStack(alignment: .leading, spacing: 4) {
                Text(healthStatus.label)
                    .font(.headline)
                    .foregroundStyle(.white)

                Text(viewModel.result.healthSummary)
                    .font(.subheadline)
                    .foregroundStyle(.white.opacity(0.9))
            }

            Spacer()
        }
        .padding()
        .background(healthGradient, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    // MARK: - Care Steps Card

    private var careCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            Label("Care Instructions", systemImage: "list.clipboard")
                .font(.headline)

            ForEach(Array(viewModel.result.careSteps.enumerated()), id: \.offset) { index, step in
                HStack(alignment: .top, spacing: 10) {
                    Image(systemName: "leaf.fill")
                        .font(.footnote)
                        .foregroundStyle(.green)
                        .frame(width: 20, alignment: .center)
                        .padding(.top, 2)

                    Text("\(index + 1). \(step)")
                        .font(.subheadline)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    // MARK: - Raw Analysis (Collapsible)

    private var rawAnalysisSection: some View {
        DisclosureGroup("Raw Analysis", isExpanded: $showRawAnalysis) {
            Text(viewModel.result.healthSummary)
                .font(.system(.caption, design: .monospaced))
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.top, 8)
        }
        .padding()
        .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    // MARK: - Save Button

    private var saveButton: some View {
        Button {
            viewModel.saveToGardenLog(context: modelContext)
        } label: {
            HStack(spacing: 8) {
                Image(systemName: viewModel.isSaved ? "checkmark.circle.fill" : "square.and.arrow.down.fill")
                Text(viewModel.isSaved ? "Saved!" : "Save to Garden Log")
                    .fontWeight(.semibold)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
        }
        .buttonStyle(.borderedProminent)
        .tint(viewModel.isSaved ? .gray : .green)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
        .disabled(viewModel.isSaved)
        .padding(.top, 4)
    }
}

#Preview {
    let sample = PlantAnalysisResult(
        plantName: "Monstera Deliciosa",
        healthSummary: "Healthy with minor yellowing on lower leaves.",
        careSteps: [
            "Water when top 2 inches of soil are dry",
            "Provide bright indirect light",
            "Wipe leaves monthly to remove dust"
        ]
    )
    NavigationStack {
        ResultView(result: sample, capturedImage: UIImage(systemName: "leaf.fill")!)
    }
}
