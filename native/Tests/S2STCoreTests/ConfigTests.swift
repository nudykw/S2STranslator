import Foundation
import Testing
@testable import S2STCore

struct ConfigTests {
    /// The MVP example config must parse 1:1 (P02_06 acceptance, checked
    /// already here as a regression guard).
    @Test("MVP config.example.yaml parses and validates")
    func mvpConfigParses() throws {
        let url = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()   // S2STCoreTests
            .deletingLastPathComponent()   // Tests
            .deletingLastPathComponent()   // native
            .deletingLastPathComponent()   // repo root
            .appendingPathComponent("mvp/config.example.yaml")
        let config = try Config.load(from: url)
        #expect(config.target.language == "ru")
        #expect(config.target.voice == "ru_RU-denis-medium")
        #expect(config.audio.mixer.source == 0.0)
        #expect(config.audio.mixer.master == 0.8)
        #expect(config.audio.mixer.translation == 1.0)
        #expect(config.engine.chunkSeconds == 2.0)
        #expect(config.engine.ttsAutoSpeed == true)
        #expect(config.engine.ttsLengthScale == 1.0)
        #expect(config.source.language == "auto")
        #expect(config.source.app == nil)
    }

    @Test("Defaults fill missing sections")
    func defaults() throws {
        let config = try Config.parse(yaml: "target:\n  language: uk\n")
        #expect(config.target.language == "uk")
        #expect(config.audio.mixer.source == 0.0)
        #expect(config.engine.sttModel == "small")
    }

    @Test("Mixer gains outside [0, 1] are rejected")
    func mixerRange() {
        #expect(throws: ConfigError.self) {
            try Config.parse(yaml: "audio:\n  mixer:\n    source: 1.5\n")
        }
    }

    @Test("Mismatched voice prefix is rejected")
    func voicePrefix() {
        #expect(throws: ConfigError.self) {
            try Config.parse(yaml: "target:\n  language: ru\n  voice: uk_UA-lada-medium\n")
        }
    }

    @Test("AVSpeech voice identifiers are accepted for ru/uk")
    func avSpeechVoiceAccepted() throws {
        let config = try Config.parse(yaml: "target:\n  language: ru\n  voice: com.apple.voice.compact.ru-RU.Milena\n")
        #expect(config.target.voice.hasPrefix("com.apple."))
    }

    @Test("Round-trip through YAML keeps values")
    func roundTrip() throws {
        let config = try Config.parse(yaml: "target:\n  language: uk\n  voice: uk_UA-lada-medium\naudio:\n  mixer:\n    master: 0.5\n")
        let yaml = try config.yamlString()
        let again = try Config.parse(yaml: yaml)
        #expect(again == config)
    }
}
