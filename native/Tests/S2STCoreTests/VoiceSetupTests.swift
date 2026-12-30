import Foundation
import Testing
@testable import S2STCore

struct VoiceSetupTests {
    private func baseConfig() -> Config {
        var config = Config()
        config.target.language = "ru"
        config.target.voice = "ru_RU-denis-medium"
        config.engine.mode = "cascade"
        config.engine.tts = "piper"
        return config
    }

    // MARK: - Current mode

    @Test("Current mode: direct wins, otherwise the TTS engine decides")
    func currentMode() {
        var config = baseConfig()
        #expect(VoiceSetupMode.current(for: config) == .piper)

        config.engine.tts = "avspeech"
        #expect(VoiceSetupMode.current(for: config) == .systemVoice)

        config.engine.mode = "direct"
        #expect(VoiceSetupMode.current(for: config) == .cloudDirect)
    }

    // MARK: - Mapping to config

    @Test("System voice mode sets cascade + avspeech and keeps the AVSpeech id")
    func applySystemVoice() throws {
        let config = baseConfig()
        let next = try VoiceSetupMode.apply(
            mode: .systemVoice, to: config, voice: "com.apple.ttsbundle.siri_female_ru-RU",
            cloudConsent: false, hasGeminiKey: false, installedPiperVoices: []
        )
        #expect(next.engine.mode == "cascade")
        #expect(next.engine.tts == "avspeech")
        #expect(next.target.voice == "com.apple.ttsbundle.siri_female_ru-RU")
        #expect(try next.validate() == ())
    }

    @Test("System voice mode accepts an empty voice (best automatic)")
    func applySystemVoiceAuto() throws {
        let next = try VoiceSetupMode.apply(
            mode: .systemVoice, to: baseConfig(), voice: "",
            cloudConsent: false, hasGeminiKey: false, installedPiperVoices: []
        )
        #expect(next.target.voice == "")
        #expect(next.engine.tts == "avspeech")
    }

    @Test("System voice mode rejects a Piper voice id")
    func applySystemVoiceRejectsPiperID() {
        #expect(throws: VoiceSetupError.systemVoiceInvalid("ru_RU-denis-medium")) {
            try VoiceSetupMode.apply(
                mode: .systemVoice, to: baseConfig(), voice: "ru_RU-denis-medium",
                cloudConsent: false, hasGeminiKey: false,
                installedPiperVoices: ["ru_RU-denis-medium"]
            )
        }
    }

    @Test("Piper mode sets cascade + piper with an installed matching voice")
    func applyPiper() throws {
        let next = try VoiceSetupMode.apply(
            mode: .piper, to: baseConfig(), voice: "ru_RU-irina-medium",
            cloudConsent: false, hasGeminiKey: false,
            installedPiperVoices: ["ru_RU-irina-medium"]
        )
        #expect(next.engine.mode == "cascade")
        #expect(next.engine.tts == "piper")
        #expect(next.target.voice == "ru_RU-irina-medium")
        #expect(try next.validate() == ())
    }

    @Test("Piper mode rejects a voice that is not installed")
    func applyPiperNotInstalled() {
        #expect(throws: VoiceSetupError.piperVoiceNotInstalled("ru_RU-denis-medium")) {
            try VoiceSetupMode.apply(
                mode: .piper, to: baseConfig(), voice: "ru_RU-denis-medium",
                cloudConsent: false, hasGeminiKey: false, installedPiperVoices: []
            )
        }
    }

    @Test("Piper mode rejects an empty voice")
    func applyPiperMissing() {
        #expect(throws: VoiceSetupError.piperVoiceMissing) {
            try VoiceSetupMode.apply(
                mode: .piper, to: baseConfig(), voice: "",
                cloudConsent: false, hasGeminiKey: false, installedPiperVoices: []
            )
        }
    }

    @Test("Piper mode rejects a voice of another language")
    func applyPiperWrongLanguage() {
        #expect(throws: VoiceSetupError.piperVoiceWrongLanguage(
            voice: "uk_UA-lada-medium", language: "ru"
        )) {
            try VoiceSetupMode.apply(
                mode: .piper, to: baseConfig(), voice: "uk_UA-lada-medium",
                cloudConsent: false, hasGeminiKey: false,
                installedPiperVoices: ["uk_UA-lada-medium"]
            )
        }
    }

    @Test("Cloud mode sets direct + api and leaves the local TTS settings alone")
    func applyCloud() throws {
        let next = try VoiceSetupMode.apply(
            mode: .cloudDirect, to: baseConfig(), voice: "",
            cloudConsent: true, hasGeminiKey: true, installedPiperVoices: []
        )
        #expect(next.engine.mode == "direct")
        #expect(next.engine.s2sBackend == "api")
        #expect(next.engine.tts == "piper")             // kept for switching back
        #expect(next.target.voice == "ru_RU-denis-medium") // kept for switching back
        #expect(try next.validate() == ())
    }

    @Test("Cloud mode is rejected without consent or without a stored key")
    func applyCloudGating() {
        #expect(throws: VoiceSetupError.cloudConsentMissing) {
            try VoiceSetupMode.apply(
                mode: .cloudDirect, to: baseConfig(), voice: "",
                cloudConsent: false, hasGeminiKey: true, installedPiperVoices: []
            )
        }
        #expect(throws: VoiceSetupError.cloudKeyMissing) {
            try VoiceSetupMode.apply(
                mode: .cloudDirect, to: baseConfig(), voice: "",
                cloudConsent: true, hasGeminiKey: false, installedPiperVoices: []
            )
        }
    }

    // MARK: - Pipeline restart rule

    @Test("A voice-only change requires a pipeline restart (P04_01)")
    func restartOnVoiceChange() {
        let old = baseConfig()
        var new = old
        new.target.voice = "ru_RU-irina-medium"
        #expect(Config.requiresPipelineRestart(old: old, new: new))

        #expect(!Config.requiresPipelineRestart(old: old, new: old))
    }

    @Test("A mode switch by the wizard requires a restart too")
    func restartOnWizardModeSwitch() throws {
        let old = baseConfig()
        let cloud = try VoiceSetupMode.apply(
            mode: .cloudDirect, to: old, voice: "",
            cloudConsent: true, hasGeminiKey: true, installedPiperVoices: []
        )
        #expect(Config.requiresPipelineRestart(old: old, new: cloud))
    }
}
