import Foundation
import Testing
@testable import S2STCore

struct TinyASRTests {
    @Test("Config: engine.stt defaults to whisperkit and accepts tinyasr")
    func configSTTEngine() throws {
        let defaults = try Config.parse(yaml: "target:\n  language: uk\n")
        #expect(defaults.engine.stt == "whisperkit")

        let tiny = try Config.parse(yaml: "engine:\n  stt: tinyasr\n  source:\n    language: auto\n")
        #expect(tiny.engine.stt == "tinyasr")
        let pinned = try Config.parse(yaml: "engine:\n  stt: TinyASR\nsource:\n  language: ru\n")
        #expect(pinned.engine.stt == "TinyASR")
    }

    @Test("Config: tinyasr rejects a language outside the en-ru-uk pack")
    func configTinyASRLanguage() {
        #expect(throws: ConfigError.self) {
            try Config.parse(yaml: "engine:\n  stt: tinyasr\nsource:\n  language: de\n")
        }
        #expect(throws: ConfigError.self) {
            try Config.parse(yaml: "engine:\n  stt: unknown-engine\n")
        }
    }

    @Test("TinyASR parses word events JSON into text")
    func textFromEvents() {
        let json = """
        [{"text":"Привет,","start":0.0,"end":0.3},{"text":"как","start":0.3,"end":0.5},{"text":"дела?","start":0.5,"end":0.8}]
        """
        #expect(TinyASRSTT.textFromEvents(json) == "Привет, как дела?")
        #expect(TinyASRSTT.textFromEvents("[]") == "")
        #expect(TinyASRSTT.textFromEvents("not json") == "")
    }

    @Test("TinyASR constants and missing-model diagnostics")
    func constants() {
        #expect(TinyASRSTT.engineName == "tinyasr")
        #expect(TinyASRSTT.languages == ["en", "ru", "uk"])
        #expect(TinyASRSTT.recommendedThreads() >= 1)
        let empty = URL(fileURLWithPath: "/tmp/tinyasr-missing-\(UUID().uuidString)")
        #expect(!TinyASRSTT.modelsInstalled(in: empty))
    }

    @Test("TinyASR load throws a clear error when model files are absent")
    func loadMissing() async {
        let empty = URL(fileURLWithPath: "/tmp/tinyasr-missing-\(UUID().uuidString)")
        let stt = TinyASRSTT(modelsDir: empty)
        do {
            try await stt.load()
            Issue.record("expected modelsMissing")
        } catch let error as TinyASRError {
            guard case .modelsMissing = error else {
                Issue.record("unexpected error: \(error)")
                return
            }
        } catch {
            Issue.record("unexpected error type: \(error)")
        }
    }

    @Test("TinyASR live: recognises ru phrase and auto-detects the language")
    func liveRussian() async throws {
        let models = AppPaths.tinyasrModelsDir
        guard TinyASRSTT.modelsInstalled(in: models),
              let wav = Self.sampleWAV() else {
            return  // models / sample not installed on this machine
        }
        let samples = try WAVFile.read(from: wav)
        let stt = TinyASRSTT(modelsDir: models)
        try await stt.load()
        let transcript = try await stt.transcribe(samples: samples, language: "auto")
        #expect(transcript.detectedLanguage == "ru")
        #expect(transcript.text.contains("государств") || transcript.text.contains("империи"))
    }

    /// The repo's 10 s Russian sample (`mvp/smoke_capture.wav`).
    static func sampleWAV() -> URL? {
        let url = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()  // S2STCoreTests
            .deletingLastPathComponent()  // Tests
            .deletingLastPathComponent()  // native
            .deletingLastPathComponent()  // repo root
            .appendingPathComponent("mvp/smoke_capture.wav")
        return FileManager.default.fileExists(atPath: url.path) ? url : nil
    }
}
