import Foundation
import UIKit

// MARK: - Inference Errors

/// Errors that can occur during plant analysis inference.
enum InferenceError: LocalizedError {
    case modelNotLoaded
    case imageConversionFailed
    case invalidResponse(String)
    case parsingFailed(String)

    var errorDescription: String? {
        switch self {
        case .modelNotLoaded:
            return "The inference model is not loaded. Copy the two GGUF files into the app's Documents folder."
        case .imageConversionFailed:
            return "Failed to convert the UIImage to JPEG data."
        case .invalidResponse(let detail):
            return "The model returned an invalid response: \(detail)"
        case .parsingFailed(let detail):
            return "Failed to parse the model response into PlantAnalysisResult: \(detail)"
        }
    }
}

// MARK: - LLM Inference Provider Protocol

/// Abstraction over the on-device LLM backend.
/// Allows swapping between llama.cpp, the mock, or any future provider.
protocol LLMInferenceProvider {
    /// Generate a text response given a prompt and optional image data (JPEG).
    func generateResponse(prompt: String, image: Data?) async throws -> String
}

// MARK: - llama.cpp Provider

/// Production provider that uses llama.cpp via the Objective-C++ bridge.
/// Loads Gemma 4 E4B GGUF + mmproj for multimodal (image + text) inference.
struct LlamaCppProvider: LLMInferenceProvider {

    private let inference: LlamaInference

    init() throws {
        // Load model files from the app's Documents directory.
        // Transfer files via Finder: iPhone → GemmaGarden → drag files in.
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
        let modelPath = docs.appendingPathComponent("gemma-4-E4B-it-Q4_K_M.gguf").path
        let mmprojPath = docs.appendingPathComponent("mmproj-F16.gguf").path

        print("[LlamaCppProvider] Looking for model at: \(modelPath)")
        print("[LlamaCppProvider] Looking for mmproj at: \(mmprojPath)")

        guard FileManager.default.fileExists(atPath: modelPath) else {
            print("[LlamaCppProvider] Model file not found!")
            throw InferenceError.modelNotLoaded
        }
        guard FileManager.default.fileExists(atPath: mmprojPath) else {
            print("[LlamaCppProvider] mmproj file not found!")
            throw InferenceError.modelNotLoaded
        }

        do {
            let llama = try LlamaInference(
                modelPath: modelPath,
                mmprojPath: mmprojPath
            )
            self.inference = llama
        } catch {
            throw InferenceError.invalidResponse(
                error.localizedDescription
            )
        }
    }

    func generateResponse(prompt: String, image: Data?) async throws -> String {
        // Run inference on a background thread (it's CPU/GPU intensive).
        return try await withCheckedThrowingContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                do {
                    let response: String

                    if let imageData = image,
                       let uiImage = UIImage(data: imageData) {
                        response = try self.inference.generateResponse(
                            with: uiImage,
                            prompt: prompt,
                            maxTokens: 2048,
                            temperature: 0.2,
                            topK: 40
                        )
                    } else {
                        response = try self.inference.generateResponse(
                            withPrompt: prompt,
                            maxTokens: 2048,
                            temperature: 0.2,
                            topK: 40
                        )
                    }

                    continuation.resume(returning: response)
                } catch {
                    continuation.resume(throwing: InferenceError.invalidResponse(
                        error.localizedDescription
                    ))
                }
            }
        }
    }
}

// MARK: - Mock LLM Provider

/// Returns realistic sample plant analysis JSON after a simulated delay.
/// Useful for SwiftUI previews, UI testing, and development without the model.
struct MockLlmProvider: LLMInferenceProvider {

    /// A collection of sample responses representing different plant analyses.
    private static let sampleResponses: [String] = [
        """
        {
            "plant_name": "Monstera Deliciosa",
            "health_summary": "The plant appears healthy overall with vibrant green leaves. Minor browning detected on leaf tips, likely caused by low humidity or inconsistent watering.",
            "care_steps": [
                "Increase ambient humidity to 60% or higher using a humidifier or pebble tray",
                "Water when the top 2 inches of soil feel dry, approximately every 7-10 days",
                "Provide bright, indirect light and avoid direct afternoon sun",
                "Trim brown leaf tips with sterile scissors to improve appearance",
                "Fertilize monthly during spring and summer with a balanced liquid fertilizer"
            ]
        }
        """,
        """
        {
            "plant_name": "Fiddle Leaf Fig (Ficus lyrata)",
            "health_summary": "Several leaves show yellowing and brown spots, indicating possible root rot from overwatering. The soil appears waterlogged and the lower leaves are drooping.",
            "care_steps": [
                "Reduce watering immediately and allow soil to dry out completely between sessions",
                "Check roots for rot by gently removing the plant from its pot; trim any mushy brown roots",
                "Repot in fresh, well-draining soil with added perlite for aeration",
                "Ensure the pot has adequate drainage holes",
                "Place in a location with consistent, bright indirect light away from drafts"
            ]
        }
        """,
        """
        {
            "plant_name": "Snake Plant (Sansevieria trifasciata)",
            "health_summary": "The plant is in excellent condition. Leaves are upright, firm, and display healthy variegation patterns. No signs of disease or pest damage detected.",
            "care_steps": [
                "Continue current care routine as the plant is thriving",
                "Water sparingly, only when soil is completely dry, roughly every 2-3 weeks",
                "This plant tolerates low light but grows best in indirect sunlight",
                "Wipe leaves with a damp cloth monthly to remove dust buildup",
                "Repot every 2-3 years or when roots become visibly crowded"
            ]
        }
        """,
        """
        {
            "plant_name": "Peace Lily (Spathiphyllum)",
            "health_summary": "The plant is drooping significantly and leaves show widespread browning at the edges. This suggests underwatering and possible exposure to direct sunlight, which this species does not tolerate well.",
            "care_steps": [
                "Water the plant thoroughly until water drains from the bottom of the pot",
                "Move to a shaded area with only indirect or filtered light",
                "Mist the leaves daily or place near a humidifier to raise humidity",
                "Remove severely damaged leaves at the base to redirect energy to new growth",
                "Feed with a diluted balanced fertilizer every 6 weeks during the growing season"
            ]
        }
        """
    ]

    func generateResponse(prompt: String, image: Data?) async throws -> String {
        // Simulate model inference latency.
        try await Task.sleep(nanoseconds: 2_000_000_000) // 2 seconds

        let chosen = Self.sampleResponses[Int.random(in: 0..<Self.sampleResponses.count)]
        return chosen
    }
}

// MARK: - PlantInferenceService

/// Singleton service that runs Gemma 4 E4B (4-bit quantized) on-device
/// for plant health analysis. Uses a protocol-based provider so the LLM
/// backend can be swapped between llama.cpp and a mock implementation.
@Observable
final class PlantInferenceService {

    // MARK: Singleton

    static let shared = PlantInferenceService()

    // MARK: Published State

    /// Indicates whether the model is currently loaded and ready.
    private(set) var isModelLoaded: Bool = false

    /// True when the model files are missing and results are sample data, not a real analysis.
    private(set) var isDemoMode: Bool = false

    /// Indicates whether an inference request is in progress.
    private(set) var isProcessing: Bool = false

    // MARK: Private Properties

    /// The active LLM provider used for inference.
    private var provider: LLMInferenceProvider?

    /// System prompt that instructs the model to behave as a botanist
    /// and produce structured JSON output.
    private let systemPrompt = """
        You are an expert Botanist. Analyze this image of a plant. \
        First, use <|think|> to evaluate the leaf color, soil, and structural integrity. \
        Then, output a JSON response containing: plant_name, health_summary, and a care_steps array.
        """

    // MARK: Initialization

    private init() {
        loadModel()
    }

    // MARK: Model Loading

    /// Loads the appropriate LLM provider based on build configuration.
    /// Uses llama.cpp when the model files are present, otherwise falls back to the mock.
    private func loadModel() {
        // Try to load the real Gemma 4 E4B model via llama.cpp.
        // Falls back to mock if the GGUF files are not in the Documents folder.
        do {
            provider = try LlamaCppProvider()
            isModelLoaded = true
            print("[PlantInferenceService] Gemma 4 E4B loaded via llama.cpp.")
        } catch {
            print("[PlantInferenceService] llama.cpp failed: \(error.localizedDescription). Using MockLlmProvider.")
            provider = MockLlmProvider()
            isDemoMode = true
            isModelLoaded = true
        }
    }

    // MARK: Public API

    /// Analyze a plant image and return a structured result.
    ///
    /// - Parameter image: A `UIImage` of the plant to analyze.
    /// - Returns: A decoded `PlantAnalysisResult` with the plant name, health summary, and care steps.
    /// - Throws: `InferenceError` if the model is not loaded, image conversion fails, or the response cannot be parsed.
    func analyzePlant(image: UIImage) async throws -> PlantAnalysisResult {
        guard let provider else {
            throw InferenceError.modelNotLoaded
        }

        // Convert UIImage to JPEG data at high quality for the vision model.
        guard let jpegData = image.jpegData(compressionQuality: 0.85) else {
            throw InferenceError.imageConversionFailed
        }

        isProcessing = true
        defer { isProcessing = false }

        // Build the full prompt including the system instruction.
        let fullPrompt = """
            \(systemPrompt)

            Analyze the provided plant image and respond with only the JSON object.
            """

        // Run inference through the provider.
        let rawResponse = try await provider.generateResponse(prompt: fullPrompt, image: jpegData)

        // Parse the raw model output into a structured result.
        return try parseResponse(rawResponse)
    }

    // MARK: Response Parsing

    /// Parses the raw LLM output into a `PlantAnalysisResult`.
    ///
    /// Handles:
    /// - Stripping `<|think|>...<|/think|>` reasoning blocks
    /// - Extracting JSON from optional markdown code fences
    /// - Decoding the JSON to the expected struct
    private func parseResponse(_ raw: String) throws -> PlantAnalysisResult {
        var cleaned = raw

        // 1. Remove thinking blocks: <|think|>...<|/think|>
        if let regex = try? NSRegularExpression(pattern: #"<\|think\|>[\s\S]*?<\|/think\|>"#, options: []) {
            let range = NSRange(cleaned.startIndex..., in: cleaned)
            cleaned = regex.stringByReplacingMatches(in: cleaned, range: range, withTemplate: "")
        }

        // 2. Extract JSON from markdown code fences if present.
        if let regex = try? NSRegularExpression(pattern: #"```(?:json)?\s*\n?([\s\S]*?)```"#, options: []) {
            let nsString = cleaned as NSString
            if let match = regex.firstMatch(in: cleaned, range: NSRange(location: 0, length: nsString.length)),
               match.numberOfRanges > 1 {
                cleaned = nsString.substring(with: match.range(at: 1))
            }
        }

        // 3. Trim whitespace and look for the JSON object boundaries.
        cleaned = cleaned.trimmingCharacters(in: .whitespacesAndNewlines)

        // Attempt to isolate a JSON object if there is surrounding text.
        if let jsonStart = cleaned.firstIndex(of: "{"),
           let jsonEnd = cleaned.lastIndex(of: "}") {
            cleaned = String(cleaned[jsonStart...jsonEnd])
        } else {
            throw InferenceError.invalidResponse("No JSON object found in model output.")
        }

        // 4. Decode to PlantAnalysisResult.
        guard let jsonData = cleaned.data(using: .utf8) else {
            throw InferenceError.invalidResponse("Could not convert cleaned response to UTF-8 data.")
        }

        do {
            let result = try JSONDecoder().decode(PlantAnalysisResult.self, from: jsonData)
            return result
        } catch {
            throw InferenceError.parsingFailed(
                "JSON decoding failed: \(error.localizedDescription). Raw JSON: \(cleaned.prefix(500))"
            )
        }
    }
}
