import Foundation

/// Engine boundaries, mirroring the Python MVP protocols in
/// `mvp/src/s2st/{capture,vad,stt,mt,tts}.py`. The pipeline depends only
/// on these; concrete engines are chosen from the config.

public enum CaptureError: Error, LocalizedError, Sendable {
    case permissionDenied
    case unsupportedSystem(String)
    case deviceNotFound(String)
    case tapCreationFailed(Int32)
    case streamStartFailed(String)
    case captureFailed(String)

    public var errorDescription: String? {
        switch self {
        case .permissionDenied:
            return "No permission to record system audio. Open System Settings → Privacy & Security → Screen Recording & System Audio."
        case .unsupportedSystem(let what):
            return "The system does not support \(what) — macOS 14.2 or later is required."
        case .deviceNotFound(let name):
            return "Audio device not found: \(name)."
        case .tapCreationFailed(let status):
            return "Failed to create audio capture (Core Audio Taps, OSStatus \(status))."
        case .streamStartFailed(let why):
            return "Failed to start audio capture: \(why)."
        case .captureFailed(let why):
            return "Audio capture error: \(why)."
        }
    }
}

/// Captured audio is always mono, 16 kHz, Float32 — the Whisper/VAD input
/// contract (same as the MVP boundary).
public protocol AudioCapture: AnyObject, Sendable {
    /// Human-readable description of the source ("All apps",
    /// "Safari" app, ...).
    var sourceDescription: String { get }
    func start() async throws
    func stop() async
    func close()
    /// Pull `samples` mono 16 kHz samples, blocking until they arrive.
    /// Returns fewer only on stop/end-of-stream.
    func read(samples: Int) throws -> [Float]
}

public protocol STT: AnyObject, Sendable {
    /// Load / download the model(s) once. Slow (WhisperKit CoreML compile)
    /// or instant (TinyASR static models).
    func load() async throws
    /// `language == nil` or "auto" → detect the spoken language.
    func transcribe(samples: [Float], language: String?) async throws -> Transcript
}

public struct Transcript: Sendable, Equatable {
    public let text: String
    /// ISO-639-1 code as returned by Whisper ("en", "ru", "de", ...).
    public let detectedLanguage: String

    public init(text: String, detectedLanguage: String) {
        self.text = text
        self.detectedLanguage = detectedLanguage
    }
}

/// Direct speech-to-speech translation (P03_07): a phrase of audio in,
/// translated speech out, with no intermediate text. The local engine
/// was closed at Stage 1 (MPS numerics broken, CPU too slow); the
/// only backend is the Gemini Live Translate API (`engine.mode: direct`).
public protocol SpeechToSpeech: AnyObject, Sendable {
    /// Translate mono 16 kHz Float32 speech into ``target`` (ISO 639-1).
    /// Returns mono 16 kHz Float32 speech.
    func translate(samples: [Float], target: String) async throws -> [Float]
}
