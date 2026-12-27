import Foundation

/// Mixer math, ported 1:1 from the MVP (`mvp/src/s2st/mixer.py`):
///     out = master * (source_gain * source + translation_gain * translation)
/// `source_gain` defaults to 0.0 — the original is dropped and only the
/// translation is heard (D7). `master` is applied last, result clipped.
public enum Mixer {
    public enum MixerError: Error, LocalizedError, Sendable {
        case gainOutOfRange(String, Double)

        public var errorDescription: String? {
            switch self {
            case .gainOutOfRange(let name, let value):
                return "Gain \(name) = \(value) is outside [0, 1]"
            }
        }
    }

    public static func mix(
        source: [Float],
        translation: [Float],
        master: Double,
        sourceGain: Double,
        translationGain: Double
    ) throws -> [Float] {
        for (name, value) in [("master", master), ("source", sourceGain), ("translation", translationGain)] {
            guard value.isFinite, value >= 0, value <= 1 else {
                throw MixerError.gainOutOfRange(name, value)
            }
        }
        let count = max(source.count, translation.count)
        guard count > 0 else { return [] }
        var out = [Float](repeating: 0, count: count)
        let masterF = Float(master)
        let sourceF = Float(sourceGain)
        let translationF = Float(translationGain)
        for index in 0..<count {
            let src = index < source.count ? source[index] : 0
            let tr = index < translation.count ? translation[index] : 0
            let value = masterF * (sourceF * src + translationF * tr)
            out[index] = min(1, max(-1, value))
        }
        return out
    }
}
