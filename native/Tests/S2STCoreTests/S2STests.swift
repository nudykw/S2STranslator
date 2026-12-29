import Foundation
import Testing
@testable import S2STCore

struct S2STests {
    @Test("WebSocket URL targets BidiGenerateContent with the key")
    func websocketURL() throws {
        let url = GeminiLiveTranslate.websocketURL(apiKey: "KEY123")
        #expect(url.scheme == "wss")
        #expect(url.host == "generativelanguage.googleapis.com")
        #expect(url.path.contains("BidiGenerateContent"))
        let items = Dictionary(uniqueKeysWithValues:
            URLComponents(url: url, resolvingAgainstBaseURL: false)!.queryItems!
                .map { ($0.name, $0.value ?? "") })
        #expect(items["key"] == "KEY123")
        // The server rejects extra query params (1007) — only `key` is allowed.
        #expect(items.keys.sorted() == ["key"])
    }

    @Test("Setup message carries the target language and AUDIO modality")
    func setupMessage() {
        let message = GeminiLiveTranslate.setupMessage(target: "uk")
        let setup = message["setup"] as! [String: Any]
        #expect(setup["model"] as! String == "models/gemini-4-live-translate")
        let config = setup["generationConfig"] as! [String: Any]
        #expect(config["responseModalities"] as! [String] == ["AUDIO"])
        let translation = config["translationConfig"] as! [String: Any]
        #expect(translation["targetLanguageCode"] as! String == "uk")
        #expect(translation["echoTargetLanguage"] as! Bool == false)
    }

    @Test("Audio chunk message base64-encodes 16 kHz PCM")
    func audioChunkMessage() {
        let message = GeminiLiveTranslate.audioChunkMessage(data: Data([0x01, 0x02, 0x03]))
        let audio = (message["realtimeInput"] as! [String: Any])["audio"] as! [String: Any]
        #expect(audio["mimeType"] as! String == "audio/pcm;rate=16000")
        #expect(audio["data"] as! String == "AQID")
    }

    @Test("Audio stream end message")
    func audioStreamEndMessage() {
        let message = GeminiLiveTranslate.audioStreamEndMessage
        #expect(((message["realtimeInput"] as! [String: Any])["audioStreamEnd"] as! Bool) == true)
    }

    @Test("Server message parsing: setupComplete, audio, turnComplete, error")
    func parseServerMessages() throws {
        let setup = try JSONSerialization.data(withJSONObject: ["setupComplete": [:]])
        #expect(GeminiLiveTranslate.parseServerMessage(setup) == .setupComplete)

        let audio = try JSONSerialization.data(withJSONObject: [
            "serverContent": [
                "modelTurn": ["parts": [["inlineData": ["data": "AQID", "mimeType": "audio/pcm;rate=24000"]]]],
            ],
        ])
        #expect(GeminiLiveTranslate.parseServerMessage(audio) == .audio(Data([1, 2, 3])))

        let done = try JSONSerialization.data(withJSONObject: [
            "serverContent": ["turnComplete": true],
        ])
        #expect(GeminiLiveTranslate.parseServerMessage(done) == .turnComplete)

        let failure = try JSONSerialization.data(withJSONObject: [
            "error": ["message": "API key not valid. Please pass a valid API key."],
        ])
        #expect(GeminiLiveTranslate.parseServerMessage(failure) == .error("API key not valid. Please pass a valid API key."))

        let transcriptOnly = try JSONSerialization.data(withJSONObject: [
            "serverContent": ["inputTranscription": ["text": "hello"]],
        ])
        #expect(GeminiLiveTranslate.parseServerMessage(transcriptOnly) == .ignored)
        #expect(GeminiLiveTranslate.parseServerMessage(Data("not json".utf8)) == .ignored)
    }

    @Test("PCM16 conversion clamps and scales")
    func pcm16Conversion() {
        let data = GeminiLiveTranslate.pcm16(from: [0.0, 0.5, -0.5, 2.0, -2.0])
        #expect(data.count == 10)
        let values = data.withUnsafeBytes { Array($0.bindMemory(to: Int16.self)) }
        #expect(values[0] == 0)
        #expect(values[1] == 16383)
        #expect(values[2] == -16383)
        #expect(values[3] == 32767)   // clamped
        #expect(values[4] == -32767)  // clamped
    }

    @Test("rms of PCM computes on Int16 scale and survives unaligned Data")
    func rmsOfPCM() {
        var bytes = Data()
        for _ in 0..<100 {
            var v: Int16 = 1000
            withUnsafeBytes(of: &v) { bytes.append(contentsOf: $0) }
        }
        #expect(abs(GeminiLiveTranslate.rms(of: bytes) - 1000) < 0.001)
        // Unaligned slice: base address is odd, bindMemory would trap.
        let unaligned = (Data([0xFF]) + bytes).dropFirst()
        #expect(abs(GeminiLiveTranslate.rms(of: unaligned) - 1000) < 0.001)
        #expect(GeminiLiveTranslate.rms(of: Data([1])) == 0)
    }

    @Test("24 kHz PCM resamples to 16 kHz")
    func resampleTo16k() throws {
        // 2400 samples @ 24 kHz (0.1 s) -> 1600 @ 16 kHz
        var pcm = Data(capacity: 2400 * 2)
        for _ in 0..<2400 {
            var value: Int16 = 1000
            withUnsafeBytes(of: &value) { pcm.append(contentsOf: $0) }
        }
        let out = try GeminiLiveTranslate.resampleTo16k(pcm)
        // AVAudioConverter edge/priming frames shift the count slightly.
        #expect(abs(out.count - 1600) <= 32)
        #expect(abs(out[out.count / 2] - 1000.0 / 32768.0) < 0.01)
    }

    @Test("In-memory key store round-trip")
    func inMemoryKeyStore() throws {
        let store = InMemoryAPIKeyStore()
        #expect(!store.hasKey)
        #expect(throws: APIKeyStoreError.self) { try store.save("   ") }
        try store.save("  test-key  ")
        #expect(store.hasKey)
        #expect(store.key() == "test-key")
        try store.save("second")
        #expect(store.key() == "second")
        try store.delete()
        #expect(!store.hasKey)
    }

    @Test("InputAGC: boosts quiet speech towards the target, leaves loud alone")
    func inputAGC() {
        func sine(amplitude: Float, count: Int = 1600) -> [Float] {
            (0..<count).map { amplitude * sin(Float($0) * 0.2) }
        }
        func rms(_ v: [Float]) -> Float {
            (v.reduce(Float(0)) { $0 + $1 * $1 } / Float(max(1, v.count))).squareRoot()
        }
        var agc = InputAGC()
        // Loud chunk (rms ~0.35): gain must stay 1, samples untouched.
        let loud = sine(amplitude: 0.5)
        let loudOut = agc.process(loud)
        #expect(agc.gain == 1)
        #expect(loudOut == loud)
        // Quiet speech (rms ~0.007): gain rises over chunks, output gets louder.
        let quiet = sine(amplitude: 0.01)
        let quietRms = rms(quiet)
        var out = quiet
        for _ in 0..<12 { out = agc.process(quiet) }
        #expect(agc.gain > 1.5)
        #expect(rms(out) > quietRms * 1.5)
        #expect(rms(out) <= 0.2)  // bounded (clipped) above the target
        // Silence: samples unchanged.
        let silence = [Float](repeating: 0, count: 1600)
        #expect(agc.process(silence) == silence)
    }

    @Test("loadRepairing fixes a stale voice id and keeps the rest")
    func loadRepairing() throws {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("s2st-config-\(UUID().uuidString).yaml")
        defer { try? FileManager.default.removeItem(at: url) }
        let yaml = """
        target:
          language: ru
          voice: uk_UA-mykyta-high
        audio:
          mixer:
            master: 0.24
        engine:
          stt: tinyasr
          mode: cascade
        """
        try yaml.write(to: url, atomically: true, encoding: .utf8)
        // Strict load rejects the file (voice does not match the language).
        #expect(throws: ConfigError.self) { try Config.load(from: url) }
        // Repairing load keeps everything and resets only the voice.
        let repaired = try #require(Config.loadRepairing(from: url))
        #expect(repaired.target.language == "ru")
        #expect(repaired.target.voice == "ru_RU-denis-medium")
        #expect(repaired.audio.mixer.master == 0.24)
        #expect(repaired.engine.stt == "tinyasr")
        #expect(repaired.engine.mode == "cascade")
    }

    @Test("resolveDirectTarget: explicit code wins, auto falls back to ru/uk or ru")
    func resolveDirectTarget() {
        #expect(Pipeline.resolveDirectTarget("ru") == "ru")
        #expect(Pipeline.resolveDirectTarget("uk") == "uk")
        let auto = Pipeline.resolveDirectTarget("auto")
        #expect(auto == "ru" || auto == "uk")
    }

    @Test("PhraseMailbox: a yielded phrase is delivered exactly once")
    func phraseMailboxNoDuplicate() async {
        let box = PhraseMailbox()
        // No phrase yet: next() waits; yield resumes it.
        let waiter = Task { await box.next() }
        try? await Task.sleep(nanoseconds: 50_000_000)
        box.yield([1, 2, 3])
        let got = await waiter.value
        #expect(got == [1, 2, 3])
        // The next call must wait for a NEW phrase, not replay the same one.
        let next = Task { await box.next() }
        try? await Task.sleep(nanoseconds: 50_000_000)
        box.yield([4, 5])
        let second = await next.value
        #expect(second == [4, 5])
        box.finish()
    }

    @Test("Config defaults to cascade/api and validates direct mode")
    func configDirectMode() throws {
        let defaults = try Config.parse(yaml: "target:\n  language: uk\n")
        #expect(defaults.engine.mode == "cascade")
        #expect(defaults.engine.s2sBackend == "api")

        let direct = try Config.parse(yaml: "engine:\n  mode: direct\n  s2s_backend: api\n")
        #expect(direct.engine.mode == "direct")

        #expect(throws: ConfigError.self) {
            try Config.parse(yaml: "engine:\n  mode: direct\n  s2s_backend: local\n")
        }
        #expect(throws: ConfigError.self) {
            try Config.parse(yaml: "engine:\n  mode: banana\n")
        }
    }
}
