import Foundation
import Testing
@testable import S2STCore

struct PiperTests {
    private static let voicesDir = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent()
        .deletingLastPathComponent().deletingLastPathComponent()
        .appendingPathComponent("mvp/voices")

    // The ru/uk voice files under mvp/voices are gitignored local assets, so
    // these two tests are enabled only where they exist (not on a fresh CI
    // checkout) — the release build does not need them.
    @Test("Piper finds ru and uk voices in the repo", .enabled(if: FileManager.default.fileExists(atPath: PiperTests.voicesDir.path)))
    func voices() throws {
        try #require(FileManager.default.fileExists(atPath: Self.voicesDir.path))
        let piper = try PiperTTS(voicesDir: Self.voicesDir)
        #expect(!piper.voices(for: "ru").isEmpty)
        #expect(!piper.voices(for: "uk").isEmpty)
        #expect(piper.voice(for: "ru")?.id == "ru_RU-denis-medium")
    }

    @Test("Piper synthesizes mono 16 kHz speech for ru", .enabled(if: FileManager.default.fileExists(atPath: PiperTests.voicesDir.path)))
    func synthesizeRu() async throws {
        try #require(FileManager.default.fileExists(atPath: Self.voicesDir.path))
        let piper = try PiperTTS(voicesDir: Self.voicesDir)
        let audio = try await piper.synthesize(text: "Привет, как дела?", language: "ru")
        let duration = Double(audio.count) / Double(WAVFile.sampleRate)
        #expect(duration > 0.4 && duration < 4.0)
        let rms = sqrt(audio.reduce(0) { $0 + $1 * $1 } / Float(max(1, audio.count)))
        #expect(rms > 0.01)
    }
}
