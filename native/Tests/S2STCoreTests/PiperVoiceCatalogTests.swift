import Foundation
import Testing
@testable import S2STCore

struct PiperVoiceCatalogTests {
    @Test("voice id parses into locale, name and quality")
    func idParses() throws {
        let voice = try #require(PiperVoiceCatalog.Voice(id: "ru_RU-denis-medium"))
        #expect(voice.locale == "ru_RU")
        #expect(voice.name == "denis")
        #expect(voice.quality == "medium")
        #expect(voice.language == "ru")
        #expect(voice.repoPath == "ru/ru_RU/denis/medium/ru_RU-denis-medium")
    }

    @Test("names with underscores and dashes parse correctly")
    func trickyNamesParse() throws {
        let libritts = try #require(PiperVoiceCatalog.Voice(id: "en_US-libritts_r-medium"))
        #expect(libritts.name == "libritts_r")
        #expect(libritts.quality == "medium")
        #expect(libritts.language == "en")
        let vctk = try #require(PiperVoiceCatalog.Voice(id: "en_GB-vctk-medium"))
        #expect(vctk.locale == "en_GB")
        #expect(vctk.language == "en")
        #expect(PiperVoiceCatalog.Voice(id: "no-dash") == nil)
        #expect(PiperVoiceCatalog.Voice(id: "broken") == nil)
    }

    @Test("URL is percent-encoded (non-ASCII id exists in the catalog)")
    func urlEncoding() throws {
        let voice = try #require(PiperVoiceCatalog.Voice(id: "pt_PT-tugão-medium"))
        let url = try #require(PiperVoiceDownloader.url(for: voice, suffix: ".onnx"))
        #expect(url.absoluteString.contains("pt_PT-tug%C3%A3o-medium.onnx"))
        #expect(url.absoluteString.hasPrefix("https://huggingface.co/rhasspy/piper-voices/resolve/main/pt/pt_PT/tug%C3%A3o/medium/"))
    }

    @Test("catalog covers ru/uk and every Apple Translation language the app offers")
    func catalogCoversLanguages() {
        #expect(PiperVoiceCatalog.voices(for: "ru").count == 5)
        #expect(PiperVoiceCatalog.voices(for: "uk").count == 6)
        #expect(PiperVoiceCatalog.voices(for: "ru").contains { $0.id == "ru_RU-denis-medium" })
        #expect(PiperVoiceCatalog.voices(for: "uk").contains { $0.id == "uk_UA-lada-medium" })
        // Apple Translation supports these 19 base languages (s2st languages).
        let appleLanguages = ["ar", "de", "en", "es", "fr", "hi", "id", "it", "ja", "ko",
                              "nl", "pl", "pt", "ru", "th", "tr", "uk", "vi", "zh"]
        for language in appleLanguages {
            #expect(!PiperVoiceCatalog.voices(for: language).isEmpty, "no Piper voice for \(language)")
        }
        #expect(PiperVoiceCatalog.all.count == PiperVoiceCatalog.ids.count)
        #expect(PiperVoiceCatalog.voice(id: "ru_RU-denis-medium") != nil)
        #expect(PiperVoiceCatalog.voice(id: "xx_XX-nope-medium") == nil)
    }
}

struct VoiceSampleTests {
    @Test("voice sample phrase exists per language; fallback is English")
    func samples() {
        #expect(VoiceSample.text(for: "ru").contains("Привет"))
        #expect(VoiceSample.text(for: "uk").contains("Привіт"))
        #expect(VoiceSample.text(for: "de-DE") == VoiceSample.text(for: "de"))
        #expect(VoiceSample.text(for: "xx") == VoiceSample.fallback)
        #expect(VoiceSample.text(for: "EN") == VoiceSample.text(for: "en"))
    }
}
