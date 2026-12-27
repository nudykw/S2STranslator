#if canImport(FluidAudio)
import FluidAudio
import OSLog
import Foundation

public enum VADError: Error, LocalizedError, Sendable {
    case modelLoadFailed(String)

    public var errorDescription: String? {
        switch self {
        case .modelLoadFailed(let why): return "Failed to load VAD model: \(why)"
        }
    }
}

/// Streaming Silero VAD on Apple Silicon via FluidAudio (CoreML).
///
/// Replaces the planned sherpa-onnx path: the sherpa-onnx SwiftPM package
/// pulls `onnxruntime-libs` whose macOS xcframework zip fails to extract
/// in SwiftPM (broken symlink), plus ~146 MB per platform. FluidAudio
/// ships Silero VAD as a CoreML model and has no binary dependencies.
///
/// Phrases are emitted as mono 16 kHz Float32 arrays:
/// * speech start/end come from FluidAudio's Silero state machine
///   (hysteresis: threshold / negativeThresholdOffset, minSilenceDuration);
/// * `maxSpeechDuration` is enforced here (FluidAudio does not cap a
///   running segment), like the MVP `chunk_seconds` fix for latency.
public final class SileroVAD: @unchecked Sendable {
    private static func dbg(_ message: String) {
        Logger(subsystem: "local.s2st.translator", category: "vad")
            .info("\(message, privacy: .public)")
    }
    public static let chunkSize = 4096        // FluidAudio model window (256 ms)
    public static let sampleRate = 16_000

    private let manager: VadManager
    private let segmentation: VadSegmentationConfig
    private let maxSpeechSamples: Int
    private let minSpeechSamples: Int
    private var state: VadStreamState
    private var pending: [Float] = []
    private var buffer: [Float] = []
    private var bufferStart = 0
    private var processed = 0
    private var speechStart: Int?

    private init(manager: VadManager, segmentation: VadSegmentationConfig) {
        self.manager = manager
        self.segmentation = segmentation
        self.maxSpeechSamples = Int(segmentation.maxSpeechDuration * Double(Self.sampleRate))
        self.minSpeechSamples = Int(segmentation.minSpeechDuration * Double(Self.sampleRate))
        self.state = VadStreamState.initial()
    }

    /// Load (downloading on first use) the Silero VAD CoreML model.
    public static func load(
        modelDirectory: URL = AppPaths.modelsDir,
        threshold: Float = 0.5,
        minSilenceDuration: Double = 0.25,
        minSpeechDuration: Double = 0.3,
        maxSpeechDuration: Double = 2.0
    ) async throws -> SileroVAD {
        let config = VadConfig(defaultThreshold: threshold)
        let manager: VadManager
        do {
            manager = try await VadManager(config: config, modelDirectory: modelDirectory)
        } catch {
            throw VADError.modelLoadFailed(error.localizedDescription)
        }
        let segmentation = VadSegmentationConfig(
            minSpeechDuration: minSpeechDuration,
            minSilenceDuration: minSilenceDuration,
            maxSpeechDuration: maxSpeechDuration,
            speechPadding: 0.1,
            silenceThresholdForSplit: 0.3
        )
        return SileroVAD(manager: manager, segmentation: segmentation)
    }

    /// Feed audio; returns phrases completed on this call.
    public func feed(_ samples: [Float]) async -> [[Float]] {
        var phrases: [[Float]] = []
        pending.append(contentsOf: samples)
        var offset = 0
        while pending.count - offset >= Self.chunkSize {
            let chunk = Array(pending[offset..<(offset + Self.chunkSize)])
            offset += Self.chunkSize
            await processChunk(chunk, phrases: &phrases)
        }
        if offset > 0 {
            pending.removeFirst(offset)
        }
        return phrases
    }

    /// Finish the current phrase (end of stream).
    public func flush() async -> [[Float]] {
        var phrases: [[Float]] = []
        if !pending.isEmpty {
            // Pad the tail with silence to a full model window.
            var tail = pending
            pending.removeAll()
            tail.append(contentsOf: [Float](repeating: 0, count: Self.chunkSize - tail.count))
            await processChunk(tail, phrases: &phrases)
        }
        if let start = speechStart {
            appendPhrase(from: start, to: processed, into: &phrases)
            speechStart = nil
        }
        state = VadStreamState.initial()
        trimBuffer()
        return phrases
    }

    public func reset() {
        state = VadStreamState.initial()
        pending.removeAll()
        buffer.removeAll()
        bufferStart = 0
        processed = 0
        speechStart = nil
    }

    private func processChunk(_ chunk: [Float], phrases: inout [[Float]]) async {
        do {
            let result = try await manager.processStreamingChunk(
                chunk, state: state, config: segmentation
            )
            state = result.state
            buffer.append(contentsOf: chunk)
            processed += chunk.count

            if let event = result.event {
                switch event.kind {
                case .speechStart:
                    speechStart = event.sampleIndex
                case .speechEnd:
                    if let start = speechStart {
                        appendPhrase(from: start, to: event.sampleIndex, into: &phrases)
                    }
                    speechStart = nil
                }
            }
            // Hard cap on a running phrase (FluidAudio does not cap it):
            // emit and keep collecting the remainder as a new phrase.
            if let start = speechStart, processed - start >= maxSpeechSamples {
                appendPhrase(from: start, to: processed, into: &phrases)
                speechStart = processed
            }
            trimBuffer()
        } catch {
            // A failed chunk must not kill the pipeline.
            Self.dbg("VAD processStreamingChunk error: \(error.localizedDescription)")
        }
    }

    private func appendPhrase(from start: Int, to end: Int, into phrases: inout [[Float]]) {
        let lower = max(start, bufferStart)
        let upper = min(end, bufferStart + buffer.count)
        guard upper > lower else { return }
        let phrase = Array(buffer[(lower - bufferStart)..<(upper - bufferStart)])
        guard phrase.count >= minSpeechSamples else { return }
        phrases.append(phrase)
    }

    private func trimBuffer() {
        let keepFrom = min(speechStart ?? processed, processed)
        let drop = keepFrom - bufferStart
        if drop > 0 {
            buffer.removeFirst(min(drop, buffer.count))
            bufferStart += drop
        }
    }
}
#endif
