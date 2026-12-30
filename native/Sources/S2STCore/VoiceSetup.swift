import Foundation

/// How S2STranslator voices a translation, as chosen in the voice setup
/// wizard (P04_01, D20/D24): the system AVSpeech voice, a local Piper
/// neural voice, or the opt-in cloud direct speech-to-speech mode.
public enum VoiceSetupMode: String, CaseIterable, Sendable {
    /// Cascade with `engine.tts: avspeech` (macOS built-in voices).
    case systemVoice
    /// Cascade with `engine.tts: piper` and a downloaded Piper voice.
    case piper
    /// `engine.mode: direct` — Gemini Live Translate (audio goes to the cloud).
    case cloudDirect

    /// Mode currently in effect for a config: `engine.mode: direct` wins,
    /// otherwise the TTS engine decides (Piper vs system AVSpeech).
    public static func current(for config: Config) -> VoiceSetupMode {
        if config.engine.mode.lowercased() == "direct" { return .cloudDirect }
        return config.engine.tts.lowercased() == "piper" ? .piper : .systemVoice
    }

    /// Mode applied to a copy of the config (no validation — use `apply`).
    /// `voice` is the selected voice id for the system/Piper modes and is
    /// ignored for the cloud mode.
    public func applying(to config: Config, voice: String) -> Config {
        var next = config
        switch self {
        case .systemVoice:
            next.engine.mode = "cascade"
            next.engine.tts = "avspeech"
            next.target.voice = voice
        case .piper:
            next.engine.mode = "cascade"
            next.engine.tts = "piper"
            next.target.voice = voice
        case .cloudDirect:
            // Keep `engine.tts` and `target.voice` untouched so switching
            // back to the cascade mode restores the local voice.
            next.engine.mode = "direct"
            next.engine.s2sBackend = "api"
        }
        return next
    }
}

/// Why the wizard cannot apply a mode (P04_01, D24).
public enum VoiceSetupError: Error, LocalizedError, Equatable, Sendable {
    case cloudConsentMissing
    case cloudKeyMissing
    case piperVoiceMissing
    case piperVoiceNotInstalled(String)
    case piperVoiceWrongLanguage(voice: String, language: String)
    case systemVoiceInvalid(String)

    public var errorDescription: String? {
        switch self {
        case .cloudConsentMissing:
            return "Cloud mode requires confirming that captured audio goes to Google's cloud"
        case .cloudKeyMissing:
            return "Cloud mode requires a saved Gemini API key"
        case .piperVoiceMissing:
            return "Piper mode requires choosing a voice"
        case .piperVoiceNotInstalled(let voice):
            return "Piper voice \(voice) is not installed — download it first"
        case .piperVoiceWrongLanguage(let voice, let language):
            return "Piper voice \(voice) does not match the target language \(language)"
        case .systemVoiceInvalid(let voice):
            return "System voice must be an AVSpeech identifier (com.apple.*) or empty for the best automatic voice, got \(voice)"
        }
    }
}

public extension VoiceSetupMode {
    /// Pure gate for the wizard's Apply (D24): the cloud mode needs the
    /// consent checkbox and a stored key, Piper needs an installed voice
    /// matching the target language, the system voice must be empty
    /// ("best automatically") or a `com.apple.*` AVSpeech identifier.
    func validate(
        voice: String,
        targetLanguage: String,
        cloudConsent: Bool,
        hasGeminiKey: Bool,
        installedPiperVoices: Set<String>
    ) throws {
        switch self {
        case .systemVoice:
            if !voice.isEmpty && !voice.hasPrefix("com.apple.") {
                throw VoiceSetupError.systemVoiceInvalid(voice)
            }
        case .piper:
            if voice.isEmpty { throw VoiceSetupError.piperVoiceMissing }
            if !installedPiperVoices.contains(voice) {
                throw VoiceSetupError.piperVoiceNotInstalled(voice)
            }
            let language = targetLanguage.lowercased()
            if let voiceLanguage = PiperVoiceCatalog.voice(id: voice)?.language,
               !language.isEmpty, language != "auto", voiceLanguage != language {
                throw VoiceSetupError.piperVoiceWrongLanguage(voice: voice, language: language)
            }
        case .cloudDirect:
            if !cloudConsent { throw VoiceSetupError.cloudConsentMissing }
            if !hasGeminiKey { throw VoiceSetupError.cloudKeyMissing }
        }
    }

    /// Gate + map + `Config.validate()` — exactly what the wizard's Apply
    /// does, without any UI.
    static func apply(
        mode: VoiceSetupMode,
        to config: Config,
        voice: String,
        cloudConsent: Bool,
        hasGeminiKey: Bool,
        installedPiperVoices: Set<String>
    ) throws -> Config {
        try mode.validate(
            voice: voice,
            targetLanguage: config.target.language,
            cloudConsent: cloudConsent,
            hasGeminiKey: hasGeminiKey,
            installedPiperVoices: installedPiperVoices
        )
        let next = mode.applying(to: config, voice: voice)
        try next.validate()
        return next
    }
}

public extension Config {
    /// Settings that a running `Pipeline` reads only at start — a change
    /// must restart it, otherwise the old engine keeps running silently
    /// (e.g. switched direct → cascade but still heard Gemini fragments).
    /// P04_01: `target.voice` joined the list — the pipeline keeps its
    /// config struct, so a voice change did not take effect until a
    /// manual restart.
    static func requiresPipelineRestart(old: Config, new: Config) -> Bool {
        old.engine.stt != new.engine.stt
            || old.engine.sttModel != new.engine.sttModel
            || old.engine.mt != new.engine.mt
            || old.engine.tts != new.engine.tts
            || old.engine.mode != new.engine.mode
            || old.engine.s2sBackend != new.engine.s2sBackend
            || old.engine.chunkSeconds != new.engine.chunkSeconds
            || old.source.language != new.source.language
            || old.source.app != new.source.app
            || old.target.language != new.target.language
            || old.target.voice != new.target.voice
            || old.audio.captureDevice != new.audio.captureDevice
            || old.audio.outputDevice != new.audio.outputDevice
    }
}
