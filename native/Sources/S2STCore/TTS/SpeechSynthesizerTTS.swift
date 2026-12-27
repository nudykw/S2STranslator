#if canImport(AVFAudio)
import AVFAudio
import Foundation

public enum TTSError: Error, LocalizedError, Sendable {
    case emptyText
    case noVoiceForLanguage(String)
    case synthesisFailed(String)

    public var errorDescription: String? {
        switch self {
        case .emptyText:
            return "Empty text to speak."
        case .noVoiceForLanguage(let language):
            return "No voice for language \"\(language)\". Open System Settings → Accessibility → Spoken Content → Voices and download a voice."
        case .synthesisFailed(let why):
            return "Speech synthesis error: \(why)"
        }
    }
}

/// Voice description (AVSpeechSynthesisVoice) with quality ordering.
public struct SpeechVoice: Hashable, Sendable, Identifiable {
    public enum Quality: Int, Comparable, Sendable {
        case compact = 1
        case enhanced = 2
        case premium = 3
        case other = 0

        public static func < (lhs: Quality, rhs: Quality) -> Bool {
            lhs.rawValue < rhs.rawValue
        }

        public var label: String {
            switch self {
            case .premium: return "premium"
            case .enhanced: return "enhanced"
            case .compact: return "compact"
            case .other: return "other"
            }
        }
    }

    public let id: String
    public let name: String
    public let language: String   // BCP-47, e.g. "ru-RU"
    public let quality: Quality
}

public enum SystemVoices {
    /// All installed voices for a base language code ("ru", "uk", ...).
    public static func voices(for language: String) -> [SpeechVoice] {
        let prefix = language.lowercased()
        return AVSpeechSynthesisVoice.speechVoices()
            .filter { $0.language.lowercased().hasPrefix(prefix) }
            .map { voice in
                SpeechVoice(
                    id: voice.identifier,
                    name: voice.name,
                    language: voice.language,
                    quality: SpeechVoice.Quality(rawValue: voice.quality.rawValue) ?? .other
                )
            }
            .sorted { ($0.quality, $0.id) > ($1.quality, $1.id) }
    }

    /// Best installed voice for a language (premium > enhanced > compact).
    public static func bestVoice(for language: String) -> SpeechVoice? {
        voices(for: language).first
    }

    public static func hasVoice(for language: String) -> Bool {
        bestVoice(for: language) != nil
    }
}

/// Native TTS stage (P02_05, D13): AVSpeechSynthesizer rendered to PCM
/// buffers (`write(_:toBufferCallback:)`), mono 16 kHz Float32 — same
/// contract as the MVP `PiperTTS`.
public final class SpeechSynthesizerTTS: @unchecked Sendable {
    /// Default AVSpeech rate (0.5 = AVSpeechUtteranceDefaultSpeechRate).
    public static let defaultRate: Float = AVSpeechUtteranceDefaultSpeechRate
    /// Reasonable auto-speed bounds: 0.42..0.58 around the default 0.5
    /// (0.35..0.65 sounded like a rollercoaster between phrases).
    public static let minRate: Float = 0.42
    public static let maxRate: Float = 0.58
    /// AVSpeech duration vs rate is nonlinear (measured: 0.5 -> 2.89 s,
    /// 0.65 -> 1.58 s, i.e. exponent ~2.3), so a linear rate correction
    /// overshoots badly; invert with the measured exponent instead.
    static let durationExponent: Double = 2.3
    /// Max rate change per phrase (smoothing).
    static let maxRateStep: Float = 0.03

    /// Manual `tts_length_scale` (Piper semantics: >1 slower) → AVSpeech rate.
    public static func rate(fromLengthScale scale: Double) -> Float {
        let clampedScale = min(2.0, max(0.5, scale))
        return Float(Double(defaultRate) / clampedScale)
    }

    /// Reused across utterances: the first `write` costs ~1.1 s, warm ~0.1 s.
    @MainActor private static let sharedSynthesizer = AVSpeechSynthesizer()

    private let rateLock = NSLock()
    private var lastRate: Float?

    public init() {}

    /// Synthesize `text` in `language` to mono 16 kHz samples.
    /// With `targetDuration` the rate is adapted so the audio matches it
    /// (one re-synthesis pass if the duration is off by more than 10%).
    /// Resolve a voice: an explicit AVSpeech identifier from the config
    /// wins if it exists and matches the language; otherwise the best
    /// installed voice for the language.
    public static func resolveVoice(language: String, preferredID: String?) -> SpeechVoice? {
        if let id = preferredID, !id.isEmpty,
           id.hasPrefix("com.apple."),
           let voice = AVSpeechSynthesisVoice(identifier: id),
           voice.language.lowercased().hasPrefix(language.lowercased()) {
            return SpeechVoice(
                id: voice.identifier,
                name: voice.name,
                language: voice.language,
                quality: SpeechVoice.Quality(rawValue: voice.quality.rawValue) ?? .other
            )
        }
        return SystemVoices.bestVoice(for: language)
    }

    public func synthesize(
        text: String,
        language: String,
        targetDuration: Double? = nil,
        lengthScale: Double = 1.0,
        voiceID: String? = nil
    ) async throws -> [Float] {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw TTSError.emptyText }
        guard let voice = Self.resolveVoice(language: language, preferredID: voiceID) else {
            throw TTSError.noVoiceForLanguage(language)
        }
        let baseRate = Self.rate(fromLengthScale: lengthScale)
        let autoSpeed = targetDuration != nil
        var rate = autoSpeed ? rateLock.withLock { lastRate ?? baseRate } : baseRate
        var audio = try await synthesizeOnce(text: trimmed, voice: voice, rate: rate)
        guard let targetDuration, targetDuration > 0, !audio.isEmpty else {
            return audio
        }
        let duration = Double(audio.count) / MonoResampler.targetSampleRate
        if abs(duration - targetDuration) / targetDuration <= 0.15 {
            rateLock.withLock { lastRate = rate }
            return audio
        }
        // Invert the nonlinear duration(rate) curve, then clamp to a sane
        // range and move at most maxRateStep toward the target (no jumps).
        let desiredRaw = Double(rate) * pow(duration / targetDuration, 1.0 / Self.durationExponent)
        let desired = Float(min(Double(Self.maxRate), max(Double(Self.minRate), desiredRaw)))
        var next = rate + (desired - rate) * 0.5
        next = min(rate + Self.maxRateStep, max(rate - Self.maxRateStep, next))
        next = min(Self.maxRate, max(Self.minRate, next))
        if abs(next - rate) >= 0.005 {
            audio = try await synthesizeOnce(text: trimmed, voice: voice, rate: next)
            rate = next
        }
        rateLock.withLock { lastRate = rate }
        return audio
    }

    @MainActor
    private func synthesizeOnce(
        text: String, voice: SpeechVoice, rate: Float
    ) async throws -> [Float] {
        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = AVSpeechSynthesisVoice(identifier: voice.id)
        utterance.rate = rate
        let synthesizer = Self.sharedSynthesizer
        return try await withCheckedThrowingContinuation { continuation in
            let state = SynthesisState(continuation: continuation, synthesizer: synthesizer)
            synthesizer.write(utterance) { buffer in
                state.handle(buffer)
            }
        }
    }
}

/// Collects AVSpeech buffers. `writeUtterance(_:toBufferCallback:)` does not
/// deliver a final empty buffer on macOS (verified: 36054 frames then
/// silence), so completion is detected by an idle gap in the data.
private final class SynthesisState: @unchecked Sendable {
    private let lock = NSLock()
    private let continuation: CheckedContinuation<[Float], Error>
    private var synthesizer: AVSpeechSynthesizer?
    private var collected: [Float] = []
    private var finished = false
    private var resampler: MonoResampler?
    private var idleTimer: DispatchWorkItem?
    private var hardTimer: DispatchWorkItem?
    /// Buffers arrive every <=7 ms (measured); 0.15 s idle means done.
    private let idleGap: TimeInterval = 0.15

    init(continuation: CheckedContinuation<[Float], Error>, synthesizer: AVSpeechSynthesizer) {
        self.continuation = continuation
        self.synthesizer = synthesizer
        let work = DispatchWorkItem { [self] in self.failByTimeout() }
        hardTimer = work
        DispatchQueue.global().asyncAfter(deadline: .now() + 30, execute: work)
    }

    func handle(_ buffer: Any) {
        guard let pcm = buffer as? AVAudioPCMBuffer else { return }
        lock.lock()
        if finished {
            lock.unlock()
            return
        }
        if pcm.frameLength == 0 {
            finishLocked()
            lock.unlock()
            return
        }
        if resampler == nil {
            resampler = MonoResampler(inputFormat: pcm.format)
        }
        if let resampler {
            collected.append(contentsOf: resampler.convert(pcm))
        }
        scheduleIdleLocked()
        lock.unlock()
    }

    private func scheduleIdleLocked() {
        idleTimer?.cancel()
        let work = DispatchWorkItem { [weak self] in self?.finishByTimeout() }
        idleTimer = work
        DispatchQueue.global().asyncAfter(deadline: .now() + idleGap, execute: work)
    }

    private func finishByTimeout() {
        lock.lock()
        defer { lock.unlock() }
        guard !finished else { return }
        if collected.isEmpty {
            finishLocked(throwing: TTSError.synthesisFailed("no data from synthesizer"))
        } else {
            finishLocked()
        }
    }

    private func failByTimeout() {
        lock.lock()
        defer { lock.unlock() }
        guard !finished else { return }
        finishLocked(throwing: TTSError.synthesisFailed("30 s timeout"))
    }

    private func finishLocked(throwing error: Error? = nil) {
        guard !finished else { return }
        finished = true
        idleTimer?.cancel()
        hardTimer?.cancel()
        synthesizer = nil
        if let error {
            continuation.resume(throwing: error)
        } else {
            continuation.resume(returning: collected)
        }
    }
}
#endif
