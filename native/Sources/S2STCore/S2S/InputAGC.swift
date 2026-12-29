import Foundation

/// Automatic gain control for the Gemini direct-stream input (P03_07).
///
/// Gemini Live Translate's default voice is "instant voice replication":
/// it mirrors the speaker's voice *and loudness*. A quiet source app
/// (e.g. Firefox tab volume turned down) therefore made the translated
/// voice proportionally quieter — measured: −17.3 dBFS in → −18.3 dBFS
/// out, −33.8 dBFS in → −24.1 dBFS out. Normalising each 100 ms chunk
/// towards a target RMS (with smoothing, gain never below 1) keeps the
/// model's input at a consistent level, so the output loudness stays
/// constant regardless of the source app volume.
///
/// Not thread-safe by design: it is owned by the stream's sender loop.
struct InputAGC: Sendable {
    /// Target RMS for speech chunks (0.1 ≈ −20 dBFS).
    var targetRMS: Float = 0.1
    /// Maximum boost (~+21 dB) — never amplify arbitrarily quiet noise.
    var maxGain: Float = 12
    /// Chunks quieter than this RMS do not move the gain (noise gate).
    var silenceGate: Float = 0.004
    /// Smoothing per chunk: 0 = frozen gain, 1 = jump instantly.
    var smoothing: Float = 0.25

    private(set) var gain: Float = 1

    mutating func process(_ samples: [Float]) -> [Float] {
        guard !samples.isEmpty else { return samples }
        var sum: Float = 0
        for sample in samples { sum += sample * sample }
        let rms = (sum / Float(samples.count)).squareRoot()

        if rms > silenceGate {
            let desired = min(maxGain, max(1, targetRMS / rms))
            gain += (desired - gain) * smoothing
        } else {
            // Drift back towards unity in long silence so a later, louder
            // utterance is not over-boosted.
            gain += (1 - gain) * 0.05
        }
        guard abs(gain - 1) > 0.01 else { return samples }

        var out = samples
        for index in out.indices {
            out[index] = max(-1, min(1, out[index] * gain))
        }
        return out
    }
}
