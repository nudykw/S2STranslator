import CPiper
import Foundation

/// Port of `piper_tts/phonemize_espeak.py` + `phoneme_ids.py` (ru/uk).
public final class PiperPhonemizer: @unchecked Sendable {
    public enum PhonemizerError: Error, LocalizedError, Sendable {
        case espeakInitFailed(String)

        public var errorDescription: String? {
            switch self {
            case .espeakInitFailed(let why): return "Failed to initialize espeak-ng: \(why)"
            }
        }
    }

    /// `espeak-ng-data` directory. Prefer a copy bundled inside the app
    /// (`Contents/Resources/espeak-ng-data`, see scripts/build_app.sh);
    /// fall back to Homebrew's espeak-ng install for CLI/debug builds.
    public static let defaultDataDir: String = {
        if let bundled = Bundle.main.resourceURL?
            .appendingPathComponent("espeak-ng-data").path,
            FileManager.default.fileExists(atPath: bundled + "/ru_dict") {
            return bundled
        }
        return "/opt/homebrew/share/espeak-ng-data"
    }()

    public init(dataDir: String = PiperPhonemizer.defaultDataDir) throws {
        guard cpiper_espeak_initialize(dataDir) else {
            throw PhonemizerError.espeakInitFailed(dataDir)
        }
    }

    /// Text → sentences of phoneme strings (after NFD decomposition),
    /// mirroring `piper_tts` exactly.
    public func phonemize(voice: String, text: String, vowelClusters: [[String]] = []) -> [[String]] {
        var clauses: UnsafeMutablePointer<CEspeakClause>?
        var count: Int32 = 0
        guard cpiper_espeak_phonemize_voice(voice, text, &clauses, &count) == 0, let clauses else {
            return []
        }
        defer { cpiper_espeak_free_clauses(clauses, count) }

        var sentences: [[String]] = []
        var current: [String] = []
        for index in 0..<Int(count) {
            let clause = clauses[index]
            var phonemesString = clause.phonemes.map { String(cString: $0) } ?? ""
            // Filter (lang) switches: regex `\([^)]+\)` -> ""
            phonemesString = Self.removeParenthesized(phonemesString)
            if clause.terminator != 0 {
                let scalar = UnicodeScalar(UInt8(bitPattern: clause.terminator))
                phonemesString.append(Character(scalar))
            }
            if clause.end_of_sentence == 0 {
                phonemesString += " "
            }
            let decomposed = phonemesString.decomposedStringWithCanonicalMapping
            var characters: [String] = []
            characters.reserveCapacity(decomposed.unicodeScalars.count)
            for scalar in decomposed.unicodeScalars {
                characters.append(String(scalar))
            }
            current.append(contentsOf: characters)
            if clause.end_of_sentence != 0 {
                sentences.append(Self.mergeVowelClusters(current, clusters: vowelClusters))
                current = []
            }
        }
        if !current.isEmpty {
            sentences.append(Self.mergeVowelClusters(current, clusters: vowelClusters))
        }
        return sentences
    }

    /// Phonemes of one sentence → ids (`BOS PAD ... EOS`), as in Python.
    public static func ids(for phonemes: [String], idMap: [String: [Int]]) -> [Int] {
        let pad = idMap["_"] ?? [0]
        let bos = idMap["^"] ?? [1]
        let eos = idMap["$"] ?? [2]
        var ids: [Int] = []
        ids.append(contentsOf: bos)
        ids.append(contentsOf: pad)
        for phoneme in phonemes {
            guard let mapped = idMap[phoneme] else { continue }
            ids.append(contentsOf: mapped)
            ids.append(contentsOf: pad)
        }
        ids.append(contentsOf: eos)
        return ids
    }

    static func removeParenthesized(_ text: String) -> String {
        var result = ""
        var depth = 0
        for character in text {
            if character == "(" {
                depth += 1
                continue
            }
            if character == ")", depth > 0 {
                depth -= 1
                continue
            }
            if depth == 0 {
                result.append(character)
            }
        }
        return result
    }

    static func mergeVowelClusters(_ phones: [String], clusters: [[String]]) -> [String] {
        guard !clusters.isEmpty, let maxLength = clusters.map(\.count).max() else {
            return phones
        }
        let clusterSet = Set(clusters.map { $0.joined(separator: "\u{0}") })
        var out: [String] = []
        var index = 0
        while index < phones.count {
            var matched: Int?
            let upper = min(maxLength, phones.count - index)
            if upper >= 2 {
                for length in stride(from: upper, through: 2, by: -1) {
                    let candidate = phones[index..<(index + length)].joined(separator: "\u{0}")
                    if clusterSet.contains(candidate) {
                        matched = length
                        break
                    }
                }
            }
            if let matched {
                out.append(phones[index..<(index + matched)].joined())
                index += matched
            } else {
                out.append(phones[index])
                index += 1
            }
        }
        return out
    }
}
