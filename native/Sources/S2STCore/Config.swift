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

        public init(
            stt: String = "whisperkit",
            sttModel: String = "small",
            mt: String = "apple",
            tts: String = "piper",
            ttsAutoSpeed: Bool = true,
            ttsLengthScale: Double = 1.0,
            chunkSeconds: Double = 2.0,
            latencyProfile: String = "balanced"
        ) {
            self.stt = stt
            self.sttModel = sttModel
            self.mt = mt
            self.tts = tts
            self.ttsAutoSpeed = ttsAutoSpeed
            self.ttsLengthScale = ttsLengthScale
            self.chunkSeconds = chunkSeconds
            self.latencyProfile = latencyProfile
        }

        enum CodingKeys: String, CodingKey {
            case stt
            case sttModel = "stt_model"
            case mt, tts
            case ttsAutoSpeed = "tts_auto_speed"
            case ttsLengthScale = "tts_length_scale"
            case chunkSeconds = "chunk_seconds"
            case latencyProfile = "latency_profile"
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
