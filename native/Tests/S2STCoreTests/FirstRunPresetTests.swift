import Foundation
import Testing
@testable import S2STCore

struct FirstRunPresetTests {
    @Test("Fast start: TinyASR + system voice with an empty voice id")
    func fastStart() throws {
        let config = try FirstRunPreset.fastStart.config(applyingTo: Config())
        #expect(config.engine.stt == "tinyasr")
        #expect(config.engine.tts == "avspeech")
        #expect(config.engine.mode == "cascade")
        #expect(config.target.voice == "")
        #expect(try config.validate() == ())
    }

    @Test("Best quality: WhisperKit + Piper with a matching Piper voice")
    func bestQuality() throws {
        // Start from the fast-start preset (empty voice), as onboarding does.
        let fast = try FirstRunPreset.fastStart.config(applyingTo: Config())
        let config = try FirstRunPreset.bestQuality.config(applyingTo: fast)
        #expect(config.engine.stt == "whisperkit")
        #expect(config.engine.tts == "piper")
        #expect(config.engine.mode == "cascade")
        #expect(config.target.language == "ru")
        #expect(config.target.voice == "ru_RU-denis-medium")
        #expect(try config.validate() == ())

        // Ukrainian gets the Ukrainian default voice.
        var uk = fast
        uk.target.language = "uk"
        let ukConfig = try FirstRunPreset.bestQuality.config(applyingTo: uk)
        #expect(ukConfig.target.voice == "uk_UA-lada-medium")
        #expect(try ukConfig.validate() == ())
    }

    @Test("Best quality keeps an already chosen Piper voice")
    func bestQualityKeepsVoice() throws {
        var config = Config()
        config.target.voice = "ru_RU-irina-medium"
        let next = try FirstRunPreset.bestQuality.config(applyingTo: config)
        #expect(next.target.voice == "ru_RU-irina-medium")
    }

    @Test("Cloud preset: direct Gemini mode, local voice settings kept")
    func cloud() throws {
        var config = Config()
        config.engine.tts = "piper"
        config.target.voice = "ru_RU-denis-medium"
        let next = try FirstRunPreset.cloud.config(applyingTo: config)
        #expect(next.engine.mode == "direct")
        #expect(next.engine.s2sBackend == "api")
        #expect(next.engine.tts == "piper")
        #expect(next.target.voice == "ru_RU-denis-medium")
        #expect(try next.validate() == ())
    }

    @Test("Preset <-> voice-mode mapping is one-to-one")
    func modeMapping() {
        #expect(FirstRunPreset.fastStart.voiceMode == .systemVoice)
        #expect(FirstRunPreset.bestQuality.voiceMode == .piper)
        #expect(FirstRunPreset.cloud.voiceMode == .cloudDirect)
        #expect(FirstRunPreset(voiceMode: .systemVoice) == .fastStart)
        #expect(FirstRunPreset(voiceMode: .piper) == .bestQuality)
        #expect(FirstRunPreset(voiceMode: .cloudDirect) == .cloud)
    }

    @Test("A missing config.yaml is the only first-run signal")
    func needsPreset() throws {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("s2st-preset-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        let url = dir.appendingPathComponent("config.yaml")

        #expect(FirstRunPreset.needsFirstRunPreset(configURL: url))
        #expect(FirstRunPreset.applyIfNeeded(.fastStart, to: Config(), configURL: url) != nil)

        try "target:\n  language: ru\n".write(to: url, atomically: true, encoding: .utf8)
        #expect(!FirstRunPreset.needsFirstRunPreset(configURL: url))
        // An existing config must not be touched.
        #expect(FirstRunPreset.applyIfNeeded(.fastStart, to: Config(), configURL: url) == nil)
    }
}
