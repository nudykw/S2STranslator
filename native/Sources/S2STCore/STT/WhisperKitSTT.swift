import Foundation

#if canImport(WhisperKit)
import WhisperKit

public enum STTError: Error, LocalizedError, Sendable {
    case modelLoadFailed(String)
    case transcriptionFailed(String)

    public var errorDescription: String? {
        switch self {
        case .modelLoadFailed(let why): return "Failed to load STT model: \(why)"
        case .transcriptionFailed(let why): return "Speech recognition error: \(why)"
        }
    }
}

/// STT on Apple Silicon via WhisperKit (CoreML). Replaces the planned
/// FluidAudio: FluidAudio v0.9.1 ships Parakeet/TDT only (English), which
/// D1/D11 forbid — recorded in P02_03.
public final class WhisperKitSTT: STT, @unchecked Sendable {
    /// Short model ids → WhisperKit CoreML model names (argmaxinc/whisperkit-coreml).
    public static let modelNames: [String: String] = [
        "tiny": "openai_whisper-tiny",
        "base": "openai_whisper-base",
        "small": "openai_whisper-small",
        "large-v3": "openai_whisper-large-v3_947MB",
        "turbo": "openai_whisper-large-v3_turbo_954MB",
        // MVP config name (mlx-whisper) kept for 1:1 YAML compatibility:
        "large-v3-turbo": "openai_whisper-large-v3_turbo_954MB",
    ]

    public static let defaultModel = "small"

    private let modelName: String
    private let downloadBase: URL
    private var kit: WhisperKit?
    private let lock = NSLock()

    public init(model: String = WhisperKitSTT.defaultModel, downloadBase: URL = AppPaths.modelsDir) {
        let short = model.lowercased()
        self.modelName = Self.modelNames[short] ?? model
        self.downloadBase = downloadBase
    }

    public var resolvedModelName: String { modelName }

    /// Load (and download on first use) the WhisperKit model.
    public func load() async throws {
        if kit != nil { return }
        let config = WhisperKitConfig(
            model: modelName,
            downloadBase: downloadBase,
            verbose: false,
            prewarm: true,
            load: true,
            download: true
        )
        do {
            let loaded = try await WhisperKit(config)
            lock.withLock { kit = loaded }
        } catch {
            throw STTError.modelLoadFailed(error.localizedDescription)
        }
    }

    public func transcribe(samples: [Float], language: String?) async throws -> Transcript {
        if kit == nil {
            try await load()
        }
        guard let kit else {
            throw STTError.modelLoadFailed("model is not initialized")
        }
        let requested = language?.lowercased()
        let isAuto = requested == nil || requested == "" || requested == "auto"
        let options = DecodingOptions(
            task: .transcribe,
            language: isAuto ? nil : requested,
            detectLanguage: isAuto,
            skipSpecialTokens: true,
            withoutTimestamps: true
        )
        do {
            let results = try await kit.transcribe(audioArray: samples, decodeOptions: options)
            let text = results.map(\.text).joined()
                .trimmingCharacters(in: .whitespacesAndNewlines)
            let detected = results.first?.language ?? (isAuto ? "" : (requested ?? ""))
            return Transcript(text: text, detectedLanguage: detected.lowercased())
        } catch is CancellationError {
            // The pipeline was stopped while this phrase was in flight:
            // propagate cancellation instead of reporting a recognition error.
            throw CancellationError()
        } catch {
            throw STTError.transcriptionFailed(error.localizedDescription)
        }
    }
}
#endif
