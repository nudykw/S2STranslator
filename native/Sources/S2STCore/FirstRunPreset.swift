import Foundation

/// First-run presets shown in the onboarding chooser (P04_04, D26/D28):
/// Fast start (TinyASR + system voice, ~39 MB) vs Best quality
/// (WhisperKit + a Piper voice) vs Cloud (Gemini Live Translate).
public enum FirstRunPreset: String, CaseIterable, Sendable {
    case fastStart
    case bestQuality
    case cloud

    /// The voice-setup card this preset corresponds to on the shared
    /// `VoiceModeChooser` (D28: one three-cards screen for onboarding and
    /// the wizard).
    public var voiceMode: VoiceSetupMode {
        switch self {
        case .fastStart: return .systemVoice
        case .bestQuality: return .piper
        case .cloud: return .cloudDirect
        }
    }

    public init(voiceMode: VoiceSetupMode) {
        switch voiceMode {
        case .systemVoice: self = .fastStart
        case .piper: self = .bestQuality
        case .cloudDirect: self = .cloud
        }
    }

    /// Apply the preset to a copy of the config (no validation — use
    /// `config(applyingTo:)` or `validate()` afterwards).
    public func applying(to config: Config) -> Config {
        var next = config
        switch self {
        case .fastStart:
            // TinyASR + system voice, empty voice = auto-best AVSpeech.
            next.engine.mode = "cascade"
            next.engine.stt = TinyASRSTT.engineName
            next.engine.tts = "avspeech"
            next.target.voice = ""
        case .bestQuality:
            // WhisperKit + Piper with a voice matching the target language.
            next.engine.mode = "cascade"
            next.engine.stt = "whisperkit"
            next.engine.tts = "piper"
            if next.target.voice.isEmpty || next.target.voice.hasPrefix("com.apple.") {
                next.target.voice = Self.defaultPiperVoice(for: next.target.language)
            }
        case .cloud:
            // Opt-in cloud direct mode; keep engine.tts/target.voice so
            // switching back to cascade restores the local voice.
            next.engine.mode = "direct"
            next.engine.s2sBackend = "api"
        }
        return next
    }

    /// Validate the preset result (`Config.validate()`), throwing on an
    /// invalid combination.
    public func config(applyingTo config: Config) throws -> Config {
        let next = applying(to: config)
        try next.validate()
        return next
    }

    private static func defaultPiperVoice(for language: String) -> String {
        switch language.lowercased() {
        case "ru": return "ru_RU-denis-medium"
        case "uk": return "uk_UA-lada-medium"
        default: return ""
        }
    }

    /// D26: a fresh install is detected by one fact — `config.yaml` is
    /// absent. No `UserDefaults` flag, and the `Config()` defaults stay
    /// as they are (D18).
    public static func needsFirstRunPreset(configURL: URL) -> Bool {
        !FileManager.default.fileExists(atPath: configURL.path)
    }

    /// Apply the preset only when the config file is missing; returns the
    /// new validated config, or `nil` when an existing config must not be
    /// touched.
    public static func applyIfNeeded(
        _ preset: FirstRunPreset,
        to config: Config,
        configURL: URL
    ) -> Config? {
        guard needsFirstRunPreset(configURL: configURL) else { return nil }
        return try? preset.config(applyingTo: config)
    }
}
