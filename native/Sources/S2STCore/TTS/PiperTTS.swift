import AVFoundation
import OSLog
import CPiper
import Foundation

public enum PiperError: Error, LocalizedError, Sendable {
    case voiceNotFound(String)
    case configInvalid(String)
    case synthesisFailed(String)

    public var errorDescription: String? {
        switch self {
        case .voiceNotFound(let language):
            return "No Piper voice for language \"\(language)\" in \(AppPaths.voicesDir.path)"
        case .configInvalid(let why):
            return "Invalid Piper voice config: \(why)"
        case .synthesisFailed(let why):
            return "Piper synthesis error: \(why)"
        }
    }
}

/// Piper voice config (`*.onnx.json`).
public struct PiperVoiceConfig: Codable, Sendable {
    public struct Audio: Codable, Sendable {
        public var sampleRate: Int
        enum CodingKeys: String, CodingKey { case sampleRate = "sample_rate" }
    }
    public struct Espeak: Codable, Sendable {
        public var voice: String
    }
    public struct Inference: Codable, Sendable {
        public var noiseScale: Double
        public var lengthScale: Double
        public var noiseW: Double
        enum CodingKeys: String, CodingKey {
            case noiseScale = "noise_scale"
            case lengthScale = "length_scale"
            case noiseW = "noise_w"
        }
    }

    public var audio: Audio
    public var espeak: Espeak
    public var inference: Inference
    public var numSpeakers: Int
    public var defaultSpeakerId: Int?
    public var phonemeIdMap: [String: [Int]]
    public var vowelClusters: [[String]]?

    enum CodingKeys: String, CodingKey {
        case audio, espeak, inference
        case numSpeakers = "num_speakers"
        case defaultSpeakerId = "default_speaker_id"
        case phonemeIdMap = "phoneme_id_map"
        case vowelClusters = "vowel_clusters"
    }
}

/// A voice on disk: `<id>.onnx` + `<id>.onnx.json`.
public struct PiperVoice: Sendable {
    public let id: String
    public let modelPath: String
    public let config: PiperVoiceConfig

    public var language: String { config.espeak.voice }
}

/// Piper (VITS) TTS via ONNX Runtime + espeak-ng — the same engine as the
/// Python MVP, ported to Swift (P03_05).
public final class PiperTTS: @unchecked Sendable {
    private static func dbg(_ message: String) {
        Logger(subsystem: "local.s2st.translator", category: "piper")
            .info("\(message, privacy: .public)")
    }
    /// Clamp for auto-speed by phrase duration (MVP semantics).
    public static let minLengthScale = 0.7
    public static let maxLengthScale = 1.4

    private let voicesDir: URL
    private let phonemizer: PiperPhonemizer
    private var voices: [String: PiperVoice] = [:]
    private var sessions: [String: OpaquePointer] = [:]
    private let lock = NSLock()

    public init(
        voicesDir: URL = AppPaths.voicesDir,
        espeakDataDir: String = PiperPhonemizer.defaultDataDir
    ) throws {
        self.voicesDir = voicesDir
        self.phonemizer = try PiperPhonemizer(dataDir: espeakDataDir)
        loadVoices()
    }

    public func reloadVoices() {
        lock.lock()
        defer { lock.unlock() }
        loadVoices()
    }

    private func loadVoices() {
        voices = [:]
        let contents = (try? FileManager.default.contentsOfDirectory(
            at: voicesDir, includingPropertiesForKeys: nil
        )) ?? []
        for url in contents where url.pathExtension == "json" && url.lastPathComponent.hasSuffix(".onnx.json") {
            let id = String(url.lastPathComponent.dropLast(".onnx.json".count))
            let modelURL = voicesDir.appendingPathComponent("\(id).onnx")
            guard FileManager.default.fileExists(atPath: modelURL.path),
                  let data = try? Data(contentsOf: url),
                  let config = try? JSONDecoder().decode(PiperVoiceConfig.self, from: data) else {
                continue
            }
            voices[id] = PiperVoice(id: id, modelPath: modelURL.path, config: config)
        }
    }

    /// Voices found on disk for a language ("ru", "uk", …).
    public func voices(for language: String) -> [PiperVoice] {
        lock.lock()
        defer { lock.unlock() }
        let code = language.lowercased()
        return voices.values
            .filter { $0.language.lowercased().hasPrefix(code) || $0.id.lowercased().hasPrefix(code) }
            .sorted { $0.id < $1.id }
    }

    public func voice(for language: String, preferredID: String? = nil) -> PiperVoice? {
        let available = voices(for: language)
        if let preferredID, let match = available.first(where: { $0.id == preferredID }) {
            return match
        }
        return available.first
    }

    private func session(for voice: PiperVoice) throws -> OpaquePointer {
        if let existing = sessions[voice.modelPath] {
            return existing
        }
        var errorPointer: UnsafeMutablePointer<CChar>?
        guard let opened = cpiper_open(voice.modelPath, 2, &errorPointer) else {
            let message = errorPointer.map { String(cString: $0) } ?? "unknown"
            if let errorPointer { cpiper_free_error(errorPointer) }
            throw PiperError.synthesisFailed("failed to open model: \(message)")
        }
        sessions[voice.modelPath] = opened
        return opened
    }

    /// Synthesize `text` in `language` → mono 16 kHz Float32.
    /// With `targetDuration` the length scale is adapted like in the MVP
    /// (clamp 0.7–1.4, one re-synthesis when off by more than 10 %).
    public func synthesize(
        text: String,
        language: String,
        expectedDuration: Double? = nil,
        targetDuration: Double? = nil,
        lengthScale: Double = 1.0,
        voiceID: String? = nil
    ) async throws -> [Float] {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return [] }
        guard let voice = voice(for: language, preferredID: voiceID) else {
            throw PiperError.voiceNotFound(language)
        }

        var scale = lengthScale
        var audio = try synthesizeOnce(text: trimmed, voice: voice, lengthScale: scale)
        guard let targetDuration, targetDuration > 0, !audio.isEmpty else {
            return audio
        }
        var duration = Double(audio.count) / Double(WAVFile.sampleRate)
        Self.dbg("autospeed: first dur=\(String(format: "%.2f", duration)) target=\(String(format: "%.2f", targetDuration)) scale=\(scale)")
        // Accelerate only: short translations play at natural pace instead
        // of being dragged out to the source chunk length.
        if duration / targetDuration > 1.10 {
            // Piper duration scales linearly with length_scale.
            let adjusted = min(
                Self.maxLengthScale,
                max(Self.minLengthScale, scale * targetDuration / duration)
            )
            if abs(adjusted - scale) >= 0.02 {
                scale = adjusted
                audio = try synthesizeOnce(text: trimmed, voice: voice, lengthScale: scale)
                duration = Double(audio.count) / Double(WAVFile.sampleRate)
                Self.dbg("autospeed: adjusted scale=\(String(format: "%.3f", scale)) final dur=\(String(format: "%.2f", duration))")
            } else {
                Self.dbg("autospeed: adjusted \(String(format: "%.3f", adjusted)) < 0.02 from \(scale) — kept")
            }
        }
        return audio
    }

    private func synthesizeOnce(text: String, voice: PiperVoice, lengthScale: Double) throws -> [Float] {
        let sentences = phonemizer.phonemize(
            voice: voice.language,
            text: text,
            vowelClusters: voice.config.vowelClusters ?? []
        )
        guard !sentences.isEmpty else { return [] }
        let session = try session(for: voice)
        let config = voice.config
        let speakerID: Int64 = config.numSpeakers > 1
            ? Int64(config.defaultSpeakerId ?? 0)
            : -1

        var pieces: [Float] = []
        for sentence in sentences {
            let sentenceIDs = PiperPhonemizer.ids(for: sentence, idMap: config.phonemeIdMap)
            guard sentenceIDs.count > 2 else { continue }
            let ids = sentenceIDs.map { Int64($0) }
            var samplesPointer: UnsafeMutablePointer<Float>?
            var count: Int32 = 0
            var errorPointer: UnsafeMutablePointer<CChar>?
            let status = ids.withUnsafeBufferPointer { buffer -> Int32 in
                cpiper_synthesize(
                    session,
                    buffer.baseAddress,
                    Int64(ids.count),
                    Float(config.inference.noiseScale),
                    Float(lengthScale),
                    Float(config.inference.noiseW),
                    speakerID,
                    &samplesPointer,
                    &count,
                    &errorPointer
                )
            }
            if status != 0 {
                let message = errorPointer.map { String(cString: $0) } ?? "unknown"
                if let errorPointer { cpiper_free_error(errorPointer) }
                throw PiperError.synthesisFailed(message)
            }
            guard let samplesPointer, count > 0 else { continue }
            pieces.append(contentsOf: UnsafeBufferPointer(start: samplesPointer, count: Int(count)))
            cpiper_free_samples(samplesPointer)
        }
        guard !pieces.isEmpty else { return [] }
        return Self.resampleTo16k(
            samples: pieces, sampleRate: Double(config.audio.sampleRate)
        )
    }

    private static func resampleTo16k(samples: [Float], sampleRate: Double) -> [Float] {
        guard abs(sampleRate - Double(WAVFile.sampleRate)) > 1 else { return samples }
        guard let inputFormat = AVAudioFormat(
            commonFormat: .pcmFormatFloat32,
            sampleRate: sampleRate,
            channels: 1,
            interleaved: false
        ), let inputBuffer = AVAudioPCMBuffer(
            pcmFormat: inputFormat, frameCapacity: AVAudioFrameCount(samples.count)
        ), let channel = inputBuffer.floatChannelData?[0] else {
            return samples
        }
        inputBuffer.frameLength = AVAudioFrameCount(samples.count)
        samples.withUnsafeBufferPointer { source in
            channel.update(from: source.baseAddress!, count: samples.count)
        }
        guard let resampler = MonoResampler(inputFormat: inputFormat) else { return samples }
        return resampler.convert(inputBuffer)
    }
}
