import AVFAudio
import Testing
@testable import S2STCore

struct TTSTests {
    @Test("Installed ru/uk voices are found; unknown language is not")
    func voices() {
        #expect(!SystemVoices.voices(for: "ru").isEmpty)
        #expect(!SystemVoices.voices(for: "uk").isEmpty)
        #expect(SystemVoices.voices(for: "xx").isEmpty)
        #expect(SystemVoices.bestVoice(for: "zz") == nil)
    }

    @Test("Voices are sorted by quality (best first)")
    func voiceOrdering() {
        let voices = SystemVoices.voices(for: "ru")
        for (a, b) in zip(voices, voices.dropFirst()) {
            #expect(a.quality >= b.quality)
        }
    }

    @Test("Manual length scale maps to AVSpeech rate (>1 slower)")
    func rateMapping() {
        #expect(SpeechSynthesizerTTS.rate(fromLengthScale: 1.0) == SpeechSynthesizerTTS.defaultRate)
        #expect(SpeechSynthesizerTTS.rate(fromLengthScale: 1.4) < SpeechSynthesizerTTS.defaultRate)
        #expect(SpeechSynthesizerTTS.rate(fromLengthScale: 0.8) > SpeechSynthesizerTTS.defaultRate)
        // clamped scale [0.5, 2.0]
        #expect(SpeechSynthesizerTTS.rate(fromLengthScale: 5.0) == SpeechSynthesizerTTS.rate(fromLengthScale: 2.0))
    }

    @Test("resolveVoice falls back to the best voice for a Piper/unknown id")
    func resolveVoiceFallback() {
        let best = SystemVoices.bestVoice(for: "ru")
        #expect(best != nil)
        let resolved = SpeechSynthesizerTTS.resolveVoice(language: "ru", preferredID: "ru_RU-denis-medium")
        #expect(resolved?.id == best?.id)
        #expect(SpeechSynthesizerTTS.resolveVoice(language: "ru", preferredID: nil)?.id == best?.id)
    }

    @Test("Empty text and unknown language are rejected")
    func errors() async {
        let tts = SpeechSynthesizerTTS()
        await #expect(throws: TTSError.self) {
            try await tts.synthesize(text: "   ", language: "ru")
        }
        await #expect(throws: TTSError.self) {
            try await tts.synthesize(text: "Hello", language: "xx")
        }
    }
}
