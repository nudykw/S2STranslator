import Foundation
import Yams

public enum ConfigError: Error, LocalizedError, Sendable {
    case readFailed(String)
    case parseFailed(String)
    case invalid(String)

    public var errorDescription: String? {
        switch self {
        case .readFailed(let why): return "Failed to read config: \(why)"
        case .parseFailed(let why): return "Failed to parse YAML: \(why)"
        case .invalid(let why): return "Invalid config: \(why)"
        }
    }
}

/// Native config — the same YAML schema as `mvp/config.example.yaml`
/// (P02_01, D11): `source.*`, `target.*`, `audio.*`, `engine.*`.
public struct Config: Codable, Equatable, Sendable {
    public struct Target: Codable, Equatable, Sendable {
        public var language: String = "ru"
        public var voice: String = "ru_RU-denis-medium"

        public init(language: String = "ru", voice: String = "ru_RU-denis-medium") {
            self.language = language
            self.voice = voice
        }

        enum CodingKeys: String, CodingKey { case language, voice }

        public init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            language = try c.decodeIfPresent(String.self, forKey: .language) ?? "ru"
            // Default voice follows the language (DPI D11: any language).
            let defaultVoice: String
            switch language.lowercased() {
            case "ru": defaultVoice = "ru_RU-denis-medium"
            case "uk": defaultVoice = "uk_UA-lada-medium"
            default: defaultVoice = ""
            }
            voice = try c.decodeIfPresent(String.self, forKey: .voice) ?? defaultVoice
        }
    }

    public struct Source: Codable, Equatable, Sendable {
        public var app: String?
        public var language: String

        public init(app: String? = nil, language: String = "auto") {
            self.app = app
            self.language = language
        }

        enum CodingKeys: String, CodingKey { case app, language }

        public init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            app = try c.decodeIfPresent(String.self, forKey: .app)
            language = try c.decodeIfPresent(String.self, forKey: .language) ?? "auto"
        }
    }

    public struct Mixer: Codable, Equatable, Sendable {
        public var master: Double
        public var source: Double
        public var translation: Double

        public init(master: Double = 0.8, source: Double = 0.0, translation: Double = 1.0) {
            self.master = master
            self.source = source
            self.translation = translation
        }

        enum CodingKeys: String, CodingKey { case master, source, translation }

        public init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            master = try c.decodeIfPresent(Double.self, forKey: .master) ?? 0.8
            source = try c.decodeIfPresent(Double.self, forKey: .source) ?? 0.0
            translation = try c.decodeIfPresent(Double.self, forKey: .translation) ?? 1.0
        }
    }

    public struct Audio: Codable, Equatable, Sendable {
        public var captureDevice: String
        public var outputDevice: String
        public var mixer: Mixer

        public init(
            captureDevice: String = "BlackHole 2ch",
            outputDevice: String = "default",
            mixer: Mixer = Mixer()
        ) {
            self.captureDevice = captureDevice
            self.outputDevice = outputDevice
            self.mixer = mixer
        }

        enum CodingKeys: String, CodingKey {
            case captureDevice = "capture_device"
            case outputDevice = "output_device"
            case mixer
        }

        public init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            captureDevice = try c.decodeIfPresent(String.self, forKey: .captureDevice) ?? "BlackHole 2ch"
            outputDevice = try c.decodeIfPresent(String.self, forKey: .outputDevice) ?? "default"
            mixer = try c.decodeIfPresent(Mixer.self, forKey: .mixer) ?? Mixer()
        }
    }

    public struct Engine: Codable, Equatable, Sendable {
        public var stt: String
        public var sttModel: String
        public var mt: String
        public var tts: String
        public var ttsAutoSpeed: Bool
        public var ttsLengthScale: Double
        public var chunkSeconds: Double
        public var latencyProfile: String
        public var mode: String
        public var s2sBackend: String

        public init(
            stt: String = "whisperkit",
            sttModel: String = "small",
            mt: String = "apple",
            tts: String = "piper",
            ttsAutoSpeed: Bool = true,
            ttsLengthScale: Double = 1.0,
            chunkSeconds: Double = 2.0,
            latencyProfile: String = "balanced",
            mode: String = "cascade",
            s2sBackend: String = "api"
        ) {
            self.stt = stt
            self.sttModel = sttModel
            self.mt = mt
            self.tts = tts
            self.ttsAutoSpeed = ttsAutoSpeed
            self.ttsLengthScale = ttsLengthScale
            self.chunkSeconds = chunkSeconds
            self.latencyProfile = latencyProfile
            self.mode = mode
            self.s2sBackend = s2sBackend
        }

        enum CodingKeys: String, CodingKey {
            case stt
            case sttModel = "stt_model"
            case mt, tts
            case ttsAutoSpeed = "tts_auto_speed"
            case ttsLengthScale = "tts_length_scale"
            case chunkSeconds = "chunk_seconds"
            case latencyProfile = "latency_profile"
            case mode
            case s2sBackend = "s2s_backend"
        }

        public init(from decoder: Decoder) throws {
            let c = try decoder.container(keyedBy: CodingKeys.self)
            stt = try c.decodeIfPresent(String.self, forKey: .stt) ?? "whisperkit"
            sttModel = try c.decodeIfPresent(String.self, forKey: .sttModel) ?? "small"
            mt = try c.decodeIfPresent(String.self, forKey: .mt) ?? "apple"
            tts = try c.decodeIfPresent(String.self, forKey: .tts) ?? "piper"
            ttsAutoSpeed = try c.decodeIfPresent(Bool.self, forKey: .ttsAutoSpeed) ?? true
            ttsLengthScale = try c.decodeIfPresent(Double.self, forKey: .ttsLengthScale) ?? 1.0
            chunkSeconds = try c.decodeIfPresent(Double.self, forKey: .chunkSeconds) ?? 2.0
            latencyProfile = try c.decodeIfPresent(String.self, forKey: .latencyProfile) ?? "balanced"
            mode = try c.decodeIfPresent(String.self, forKey: .mode) ?? "cascade"
            s2sBackend = try c.decodeIfPresent(String.self, forKey: .s2sBackend) ?? "api"
        }
    }

    public var source: Source = Source()
    public var target: Target = Target()
    public var audio: Audio = Audio()
    public var engine: Engine = Engine()

    public init(
        source: Source = Source(),
        target: Target = Target(),
        audio: Audio = Audio(),
        engine: Engine = Engine()
    ) {
        self.source = source
        self.target = target
        self.audio = audio
        self.engine = engine
    }

    enum CodingKeys: String, CodingKey { case source, target, audio, engine }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        source = try c.decodeIfPresent(Source.self, forKey: .source) ?? Source()
        target = try c.decodeIfPresent(Target.self, forKey: .target) ?? Target()
        audio = try c.decodeIfPresent(Audio.self, forKey: .audio) ?? Audio()
        engine = try c.decodeIfPresent(Engine.self, forKey: .engine) ?? Engine()
    }
}

extension Config {
    public static func load(from url: URL) throws -> Config {
        let text: String
        do {
            text = try String(contentsOf: url, encoding: .utf8)
        } catch {
            throw ConfigError.readFailed(error.localizedDescription)
        }
        return try parse(yaml: text)
    }

    /// Like `load`, but repairs a voice/language mismatch (e.g. a voice
    /// picked before the translation language was changed) instead of
    /// rejecting the whole config file — the app must never silently
    /// reset all settings because of one stale voice id.
    public static func loadRepairing(from url: URL) -> Config? {
        guard let text = try? String(contentsOf: url, encoding: .utf8),
              var config = try? YAMLDecoder().decode(Config.self, from: text) else {
            return nil
        }
        config.repairVoiceForLanguage()
        guard (try? config.validate()) != nil else { return nil }
        return config
    }

    /// Replace a Piper voice whose id does not match `target.language`
    /// with the default voice for that language. AVSpeech ids and an
    /// empty voice are left alone (validation accepts them).
    public mutating func repairVoiceForLanguage() {
        let language = target.language.lowercased()
        guard language == "ru" || language == "uk" else { return }
        let prefix = language == "ru" ? "ru_RU-" : "uk_UA-"
        let voice = target.voice
        if !voice.isEmpty && !voice.hasPrefix("com.apple.") && !voice.hasPrefix(prefix) {
            target.voice = language == "ru" ? "ru_RU-denis-medium" : "uk_UA-lada-medium"
        }
    }

    public static func parse(yaml: String) throws -> Config {
        let config: Config
        do {
            config = try YAMLDecoder().decode(Config.self, from: yaml)
        } catch {
            throw ConfigError.parseFailed(error.localizedDescription)
        }
        try config.validate()
        return config
    }

    public func validate() throws {
        // D11: the native stage supports any language with MT+TTS; only
        // the shape of the code is checked here.
        let language = target.language.lowercased()
        guard language.count == 2, language.allSatisfy({ $0.isLetter }) else {
            throw ConfigError.invalid("target.language: expected a 2-letter language code (ru, uk, ...), got \(target.language)")
        }
        if language == "ru" || language == "uk" {
            let prefix = language == "ru" ? "ru_RU-" : "uk_UA-"
            // Piper voice ids use the locale prefix; the native stage may
            // also store an AVSpeech identifier (com.apple...).
            let isAVSpeech = target.voice.hasPrefix("com.apple.")
            guard target.voice.isEmpty || isAVSpeech || target.voice.hasPrefix(prefix) else {
                throw ConfigError.invalid("target.voice: voice \(target.voice) does not match language \(language) (expected prefix \(prefix) or an AVSpeech identifier)")
            }
        }
        let mixer = audio.mixer
        for (name, value) in [("master", mixer.master), ("source", mixer.source), ("translation", mixer.translation)] {
            guard value.isFinite, value >= 0, value <= 1 else {
                throw ConfigError.invalid("audio.mixer.\(name): expected a number in [0, 1], got \(value)")
            }
        }
        // "mlx-whisper" is the MVP's engine name (mvp/config.example.yaml
        // parses 1:1 here) — in the native stage it maps to WhisperKit.
        let sttEngines = ["whisperkit", "tinyasr", "mlx-whisper"]
        guard sttEngines.contains(engine.stt.lowercased()) else {
            throw ConfigError.invalid("engine.stt: expected whisperkit or tinyasr, got \(engine.stt)")
        }
        if engine.stt.lowercased() == "tinyasr" {
            let srcLang = source.language.lowercased()
            let packLanguages = ["auto", "", "en", "ru", "uk"]
            guard packLanguages.contains(srcLang) else {
                throw ConfigError.invalid("engine.stt: tinyasr (en-ru-uk pack) does not know source.language \(source.language)")
            }
        }
        let ttsEngines = ["avspeech", "piper"]
        guard ttsEngines.contains(engine.tts.lowercased()) else {
            throw ConfigError.invalid("engine.tts: expected avspeech or piper, got \(engine.tts)")
        }
        guard engine.chunkSeconds.isFinite, engine.chunkSeconds > 0 else {
            throw ConfigError.invalid("engine.chunk_seconds: expected a positive number, got \(engine.chunkSeconds)")
        }
        guard engine.ttsLengthScale.isFinite, engine.ttsLengthScale >= 0.5, engine.ttsLengthScale <= 2.0 else {
            throw ConfigError.invalid("engine.tts_length_scale: expected a number in [0.5, 2.0], got \(engine.ttsLengthScale)")
        }
        let mode = engine.mode.lowercased()
        guard mode == "cascade" || mode == "direct" else {
            throw ConfigError.invalid("engine.mode: expected cascade or direct, got \(engine.mode)")
        }
        if mode == "direct" {
            guard engine.s2sBackend.lowercased() == "api" else {
                throw ConfigError.invalid("engine.s2s_backend: direct mode requires 'api' (local S2S failed Stage 1 gate G1), got \(engine.s2sBackend)")
            }
        }
    }

    public func yamlString() throws -> String {
        try YAMLEncoder().encode(self)
    }

    public func save(to url: URL) throws {
        try FileManager.default.createDirectory(
            at: url.deletingLastPathComponent(), withIntermediateDirectories: true
        )
        try yamlString().write(to: url, atomically: true, encoding: .utf8)
    }
}
