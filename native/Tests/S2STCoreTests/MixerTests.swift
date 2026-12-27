import Testing
@testable import S2STCore

struct MixerTests {
    @Test("source=0 drops the original, translation scaled by master")
    func sourceMuted() throws {
        let source = [Float](repeating: 0.25, count: 3200)
        let translation = [Float](repeating: 0.5, count: 1600)
        let out = try Mixer.mix(
            source: source, translation: translation,
            master: 0.8, sourceGain: 0.0, translationGain: 0.5
        )
        #expect(out.count == 3200)
        #expect(abs(out[0] - 0.2) < 0.001)   // 0.8 * 0.5 * 0.5
        #expect(abs(out[3199]) < 0.001)      // padding is silence
    }

    @Test("Both gains applied and result clipped to [-1, 1]")
    func mixingAndClipping() throws {
        let out = try Mixer.mix(
            source: [0.9, 0.9], translation: [0.9, 0.9],
            master: 1.0, sourceGain: 1.0, translationGain: 1.0
        )
        #expect(out == [1.0, 1.0])
    }

    @Test("Gains outside [0, 1] are rejected")
    func invalidGains() {
        #expect(throws: Mixer.MixerError.self) {
            try Mixer.mix(source: [0.1], translation: [0.1], master: 2.0, sourceGain: 0, translationGain: 1)
        }
    }
}
